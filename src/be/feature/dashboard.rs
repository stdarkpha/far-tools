#![cfg_attr(not(target_os = "linux"), allow(dead_code))]

use qtbridge::{QmlObject, qobject};
use serde_json::{Value, json};
use std::{
    collections::{BTreeMap, HashMap},
    fs,
    path::Path,
    process::Command,
    time::Instant,
};
use sysinfo::System;
#[cfg(windows)]
use sysinfo::{
    DiskRefreshKind, Disks, Networks, Pid, ProcessRefreshKind, ProcessesToUpdate, UpdateKind,
};

#[derive(Default)]
pub struct DashboardTools {
    busy: bool,
    monitor: Option<Monitor>,
}

#[allow(non_snake_case)]
#[qobject(Singleton)]
impl DashboardTools {
    #[qsignal]
    fn sampled(&mut self, reportJson: String);

    #[qsignal]
    fn processActionFailed(&mut self, message: String);

    #[qslot]
    fn processAction(&mut self, action: String, targets: String) {
        let handle = self.get_thread_handle();
        std::thread::spawn(move || {
            if let Err(error) = process_action(&action, &targets) {
                handle.invoke_mut(move |tools| tools.processActionFailed(error.to_string()));
            }
        });
    }

    #[qslot]
    fn sample(&mut self, graphs_only: bool) {
        if self.busy {
            return;
        }
        self.busy = true;
        let handle = self.get_thread_handle();
        let monitor = self.monitor.take();
        std::thread::spawn(move || {
            let mut monitor = monitor.unwrap_or_default();
            let report = monitor.sample(graphs_only).to_string();
            handle.invoke_mut(move |tools| {
                tools.monitor = Some(monitor);
                tools.busy = false;
                tools.sampled(report);
            });
        });
    }
}

#[cfg(target_os = "linux")]
fn process_action(action: &str, targets: &str) -> std::io::Result<()> {
    use rustix::process::{Pid, PidfdFlags, Signal, pidfd_open, pidfd_send_signal};
    use std::io::Error;
    let targets: Vec<(i32, u64)> = serde_json::from_str(targets)?;
    let mut handles = Vec::new();
    for (raw, start) in targets {
        let pid = Pid::from_raw(raw)
            .filter(|_| raw > 0)
            .ok_or_else(|| Error::other("Invalid PID"))?;
        let path = Path::new("/proc").join(raw.to_string());
        // Pin each process before checking its start tick. Never signal a reused PID.
        let fd = pidfd_open(pid, PidfdFlags::empty())?;
        let stat = fs::read(path.join("stat"))?;
        if process_stat(&String::from_utf8_lossy(&stat)).map(|s| s.2) != Some(start) {
            return Err(Error::other(
                "The selected process has changed. Refresh and try again.",
            ));
        }
        if action == "reveal" {
            let exe = fs::read_link(path.join("exe"))?;
            let url = url::Url::from_file_path(exe)
                .map_err(|_| Error::other("Invalid executable path"))?;
            return crate::be::utils::files::reveal_file(url.as_str());
        }
        if raw == 1 || raw as u32 == std::process::id() {
            return Err(Error::other(
                "Cannot end the system manager or this application.",
            ));
        }
        handles.push(fd);
    }
    let signal = match action {
        "end" => Signal::TERM,
        "force" => Signal::KILL,
        _ => return Err(Error::other("Unknown process action")),
    };
    for fd in handles {
        match pidfd_send_signal(fd, signal) {
            Ok(()) | Err(rustix::io::Errno::SRCH) => (),
            Err(err) => return Err(err.into()),
        }
    }
    Ok(())
}

#[cfg(windows)]
fn process_action(action: &str, targets: &str) -> std::io::Result<()> {
    use std::{io::Error, os::windows::process::CommandExt};
    let targets: Vec<(u32, u64)> = serde_json::from_str(targets)?;
    let pids: Vec<_> = targets.iter().map(|t| Pid::from_u32(t.0)).collect();
    let mut system = System::new();
    system.refresh_processes_specifics(
        ProcessesToUpdate::Some(&pids),
        true,
        ProcessRefreshKind::nothing().with_exe(UpdateKind::Always),
    );
    // Check every target before touching any: a reused PID has a new start time.
    let processes = targets
        .iter()
        .map(|&(pid, start)| {
            system
                .process(Pid::from_u32(pid))
                .filter(|p| pid != 0 && p.start_time() == start)
                .ok_or_else(|| Error::other("Process has already exited"))
        })
        .collect::<std::io::Result<Vec<_>>>()?;
    if processes.is_empty() {
        return Err(Error::other("No process selected"));
    }
    if action == "reveal" {
        let url = processes[0]
            .exe()
            .and_then(|path| url::Url::from_file_path(path).ok())
            .ok_or_else(|| Error::other("Executable location is unavailable"))?;
        return crate::be::utils::files::reveal_file(url.as_str());
    }
    let mut kill = Command::new("taskkill.exe");
    match action {
        "end" => {}
        "force" => {
            kill.arg("/F");
        }
        _ => return Err(Error::other("Unknown process action")),
    }
    for (pid, _) in &targets {
        kill.arg("/PID").arg(pid.to_string());
    }
    // CREATE_NO_WINDOW
    let output = kill.creation_flags(0x0800_0000).output()?;
    if !output.status.success() {
        return Err(Error::other(
            String::from_utf8_lossy(&output.stderr).trim().to_owned(),
        ));
    }
    Ok(())
}

#[cfg(not(any(target_os = "linux", windows)))]
fn process_action(_: &str, _: &str) -> std::io::Result<()> {
    Err(std::io::Error::other("Process actions require Linux"))
}

type Counters = [u64; 2];
type Devices = BTreeMap<String, Counters>;

#[derive(Default)]
struct Monitor {
    system: System,
    at: Option<Instant>,
    cpu: Option<Counters>,
    disk: Devices,
    net: Devices,
    // PID and start tick together distinguish a reused PID.
    processes: HashMap<(u32, u64), (u64, Option<Counters>)>,
}

fn rates(now: Counters, old: Option<Counters>, seconds: f64) -> [Option<f64>; 2] {
    [0, 1].map(|i| {
        let delta = now[i].checked_sub(old?[i])?;
        (seconds > 0.0).then(|| delta as f64 / seconds)
    })
}

fn aggregate(now: &Devices, old: &Devices, seconds: f64) -> [Option<f64>; 2] {
    if now.is_empty() || !now.keys().eq(old.keys()) {
        return [None; 2];
    }
    let mut sum = [Some(0.0); 2];
    for (name, counters) in now {
        let pair = rates(*counters, old.get(name).copied(), seconds);
        sum = [0, 1].map(|i| Some(sum[i]? + pair[i]?));
    }
    sum
}

fn cpu_ticks() -> Option<Counters> {
    let stat = fs::read_to_string("/proc/stat").ok()?;
    let mut fields = stat.lines().next()?.split_whitespace().skip(1);
    // Guest ticks are already included in user/nice. Idle includes iowait.
    let mut ticks = [0u64; 8];
    for tick in &mut ticks {
        *tick = fields.next()?.parse().ok()?;
    }
    Some([ticks.iter().sum(), ticks[3] + ticks[4]])
}

fn percent(ticks: Option<u64>, total: Option<u64>) -> Option<f64> {
    Some((100.0 * ticks? as f64 / total.filter(|n| *n > 0)? as f64).min(100.0))
}

#[cfg(windows)]
fn network() -> Devices {
    Networks::new_with_refreshed_list()
        .iter()
        .map(|(name, data)| {
            let totals = [data.total_received(), data.total_transmitted()];
            (name.clone(), totals)
        })
        .collect()
}

#[cfg(windows)]
fn disk_io() -> Devices {
    Disks::new_with_refreshed_list_specifics(DiskRefreshKind::nothing().with_io_usage())
        .iter()
        .map(|disk| {
            let usage = disk.usage();
            (
                disk.mount_point().to_string_lossy().into_owned(),
                [usage.total_read_bytes, usage.total_written_bytes],
            )
        })
        .collect()
}

/// PIDs owning a titled, visible, non-tool window: the "Apps" group.
#[cfg(windows)]
fn window_pids() -> std::collections::HashSet<u32> {
    type Visit = unsafe extern "system" fn(*mut std::ffi::c_void, isize) -> i32;
    #[link(name = "user32")]
    unsafe extern "system" {
        fn EnumWindows(visit: Visit, data: isize) -> i32;
        fn IsWindowVisible(window: *mut std::ffi::c_void) -> i32;
        fn GetWindowTextLengthW(window: *mut std::ffi::c_void) -> i32;
        fn GetWindowLongW(window: *mut std::ffi::c_void, index: i32) -> i32;
        fn GetWindowThreadProcessId(window: *mut std::ffi::c_void, pid: *mut u32) -> u32;
    }
    unsafe extern "system" fn visit(window: *mut std::ffi::c_void, data: isize) -> i32 {
        // SAFETY: `data` is the set below, alive for the whole synchronous enumeration.
        unsafe {
            const GWL_EXSTYLE: i32 = -20;
            const WS_EX_TOOLWINDOW: i32 = 0x80;
            if IsWindowVisible(window) != 0
                && GetWindowTextLengthW(window) > 0
                && GetWindowLongW(window, GWL_EXSTYLE) & WS_EX_TOOLWINDOW == 0
            {
                let mut pid = 0;
                GetWindowThreadProcessId(window, &mut pid);
                (*(data as *mut std::collections::HashSet<u32>)).insert(pid);
            }
        }
        1
    }
    let mut pids = std::collections::HashSet::new();
    // SAFETY: the callback only runs during this call.
    unsafe { EnumWindows(visit, &raw mut pids as isize) };
    pids
}

#[cfg(not(windows))]
fn network() -> Devices {
    fs::read_to_string("/proc/net/dev")
        .unwrap_or_default()
        .lines()
        .filter_map(|line| {
            let (name, fields) = line.rsplit_once(':')?;
            let name = name.trim();
            if name == "lo" {
                return None;
            }
            let mut fields = fields.split_whitespace();
            Some((
                name.to_owned(),
                [fields.next()?.parse().ok()?, fields.nth(7)?.parse().ok()?],
            ))
        })
        .collect()
}

#[cfg(not(windows))]
fn disk_io() -> Devices {
    // /sys/block omits partitions. Count backing devices, not stacked dm/md layers.
    fs::read_dir("/sys/block")
        .into_iter()
        .flatten()
        .flatten()
        .filter_map(|entry| {
            let name = entry.file_name().into_string().ok()?;
            let path = entry.path();
            if ["loop", "ram", "zram"]
                .iter()
                .any(|prefix| name.starts_with(prefix))
                || fs::read_dir(path.join("slaves")).ok()?.next().is_some()
            {
                return None;
            }
            let stat = fs::read_to_string(path.join("stat")).ok()?;
            let mut fields = stat.split_whitespace();
            let mut sectors = |skip| fields.nth(skip)?.parse::<u64>().ok()?.checked_mul(512);
            Some((name, [sectors(2)?, sectors(3)?]))
        })
        .collect()
}

fn group(cgroup: &str, uid: Option<u32>) -> &'static str {
    if app_unit(cgroup).is_some() {
        "apps"
    } else if cgroup.contains("/system.slice/") || !uid.is_some_and(|id| id >= 1000 && id != 65534)
    {
        "system"
    } else {
        "background"
    }
}

fn app_unit(cgroup: &str) -> Option<&str> {
    if cgroup.contains("/system.slice/") {
        return None;
    }
    cgroup
        .lines()
        .flat_map(|line| line.split('/'))
        .find(|part| {
            // flatpak-*.service units are session helpers, not apps.
            ((part.starts_with("app-") || part.starts_with("snap."))
                && (part.ends_with(".scope") || part.ends_with(".service")))
                || (part.starts_with("flatpak-") && part.ends_with(".scope"))
        })
}

// app-[launcher-]<id>-<random>.scope or app-[launcher-]<id>[@<random>].service
fn app_name(unit: &str) -> Option<String> {
    let stem = unit.rsplit_once('.')?.0;
    let id = if let Some(snap) = stem.strip_prefix("snap.") {
        snap.split('.').next()?
    } else {
        let stem = stem.split('@').next()?;
        let stem = match stem.rsplit_once('-') {
            Some((head, tail)) if tail.bytes().all(|b| b.is_ascii_digit()) => head,
            _ => stem,
        };
        stem.rsplit('-').next()?.rsplit('.').next()?
    };
    Some(id.replace("\\x2d", "-")).filter(|s| !s.is_empty())
}

fn field(text: &str, key: &str) -> Option<u64> {
    text.lines()
        .find_map(|line| line.strip_prefix(key))?
        .split_whitespace()
        .next()?
        .parse()
        .ok()
}

fn process_io(path: &Path) -> Option<Counters> {
    let io = fs::read_to_string(path.join("io")).ok()?;
    Some([field(&io, "read_bytes:")?, field(&io, "write_bytes:")?])
}

fn process_stat(stat: &str) -> Option<(&str, u64, u64)> {
    // comm can itself contain spaces and closing parentheses.
    let (prefix, rest) = stat.rsplit_once(')')?;
    let name = prefix.split_once('(')?.1;
    let mut fields = rest.split_whitespace();
    let user = fields.nth(11)?.parse::<u64>().ok()?;
    let system = fields.next()?.parse::<u64>().ok()?;
    Some((
        name,
        user.checked_add(system)?,
        fields.nth(6)?.parse().ok()?,
    ))
}

fn hwmon_temp(dir: &Path) -> Option<f64> {
    let raw = fs::read_to_string(dir.join("temp1_input")).ok()?;
    Some(raw.trim().parse::<f64>().ok()? / 1000.0)
}

fn cpu_temp() -> Option<f64> {
    // temp1 is the package/Tctl reading on all of these drivers.
    fs::read_dir("/sys/class/hwmon")
        .ok()?
        .flatten()
        .find_map(|entry| {
            let name = fs::read_to_string(entry.path().join("name")).ok()?;
            ["k10temp", "zenpower", "coretemp", "cpu_thermal"]
                .contains(&name.trim())
                .then(|| hwmon_temp(&entry.path()))?
        })
}

#[derive(Debug, Default, PartialEq)]
struct Gpu {
    by_pid: HashMap<u32, u8>,
    name: Option<String>,
    usage: Option<u8>,
    vram: Option<u64>,
    total_vram: Option<u64>,
    temp: Option<f64>,
}

fn nvidia(line: &str) -> Option<Gpu> {
    let mut fields = line.splitn(5, ',').map(str::trim);
    let usage = fields.next()?.parse().ok().filter(|n| *n <= 100);
    let mut mib = || fields.next()?.parse::<u64>().ok()?.checked_mul(1 << 20);
    let (vram, total_vram) = (mib(), mib());
    Some(Gpu {
        by_pid: HashMap::new(),
        usage,
        vram,
        total_vram,
        temp: fields.next()?.parse().ok(),
        name: Some(fields.next()?.to_owned()),
    })
}

fn parse_pmon(text: &str) -> HashMap<u32, u8> {
    // GPU index, PID, context type, SM utilization (%), memory, ...
    text.lines()
        .filter_map(|line| {
            let mut fields = line.split_whitespace();
            let pid = fields.nth(1)?.parse().ok()?;
            let usage = fields.nth(1)?.parse::<u8>().ok().filter(|n| *n <= 100)?;
            Some((pid, usage))
        })
        .collect()
}

fn gpu(graphs_only: bool) -> Gpu {
    let mut fallback = Gpu::default();
    for entry in fs::read_dir("/sys/class/drm")
        .into_iter()
        .flatten()
        .flatten()
    {
        let name = entry.file_name();
        if name
            .to_string_lossy()
            .strip_prefix("card")
            .and_then(|n| n.parse::<u32>().ok())
            .is_none()
        {
            continue;
        }
        let device = entry.path().join("device");
        let attr = |key: &str| {
            fs::read_to_string(device.join(key))
                .ok()
                .map(|s| s.trim().to_owned())
                .filter(|s| !s.is_empty())
        };
        let vendor = attr("vendor");
        if vendor.as_deref() == Some("0x10de")
            && let Ok(output) = Command::new("/usr/bin/nvidia-smi")
                .args([
                    "--query-gpu=utilization.gpu,memory.used,memory.total,temperature.gpu,name",
                    "--format=csv,noheader,nounits",
                ])
                .output()
            && output.status.success()
            && let Some(mut gpu) = String::from_utf8_lossy(&output.stdout)
                .lines()
                .next()
                .and_then(nvidia)
        {
            if !graphs_only
                && let Ok(sample) = Command::new("/usr/bin/nvidia-smi")
                    .args(["pmon", "-i", "0", "-s", "u", "-c", "1"])
                    .output()
                && sample.status.success()
            {
                gpu.by_pid = parse_pmon(&String::from_utf8_lossy(&sample.stdout));
            }
            return gpu;
        }
        let name = attr("product_name").or_else(|| {
            Some(format!(
                "{} {}",
                match vendor.as_deref()? {
                    "0x1002" => "AMD",
                    "0x8086" => "Intel",
                    "0x10de" => "NVIDIA",
                    id => id,
                },
                attr("device")?
            ))
        });
        let found = Gpu {
            by_pid: HashMap::new(),
            name,
            usage: attr("gpu_busy_percent")
                .and_then(|s| s.parse().ok())
                .filter(|n| *n <= 100),
            vram: attr("mem_info_vram_used").and_then(|s| s.parse().ok()),
            total_vram: attr("mem_info_vram_total").and_then(|s| s.parse().ok()),
            temp: fs::read_dir(device.join("hwmon"))
                .into_iter()
                .flatten()
                .flatten()
                .find_map(|entry| hwmon_temp(&entry.path())),
        };
        if found.usage.is_some() {
            return found;
        }
        if fallback.name.is_none() {
            fallback = found;
        }
    }
    fallback
}

impl Monitor {
    #[cfg(windows)]
    fn processes(
        &mut self,
        _total: Option<u64>,
        seconds: f64,
        gpu: &HashMap<u32, u8>,
    ) -> Vec<Value> {
        self.system.refresh_processes_specifics(
            ProcessesToUpdate::All,
            true,
            ProcessRefreshKind::nothing()
                .with_cpu()
                .with_memory()
                .with_disk_usage(),
        );
        let old = std::mem::take(&mut self.processes);
        let apps = window_pids();
        let cores = self.system.cpus().len().max(1) as f32;
        let mut list = Vec::new();
        for (pid, process) in self.system.processes() {
            let (pid, start) = (pid.as_u32(), process.start_time());
            if pid == 0 {
                continue;
            }
            let usage = process.disk_usage();
            // Windows counts all process I/O here, not only disk.
            let io = Some([usage.total_read_bytes, usage.total_written_bytes]);
            self.processes.insert((pid, start), (0, io));
            let prev = old.get(&(pid, start));
            let [read, write] =
                io.map_or([None; 2], |now| rates(now, prev.and_then(|p| p.1), seconds));
            let group = if apps.contains(&pid) {
                "apps"
            } else if process.session_id().is_none_or(|id| id.as_u32() == 0) {
                "system"
            } else {
                "background"
            };
            list.push(json!({
                "pid": pid, "start": start, "name": process.name().to_string_lossy(),
                "group": group, "app": null,
                "cpu": prev.map(|_| (process.cpu_usage() / cores).min(100.0)),
                "gpu": gpu.get(&pid), "ram": process.memory(), "read": read, "write": write,
            }));
        }
        list
    }

    #[cfg(not(windows))]
    fn processes(
        &mut self,
        total: Option<u64>,
        seconds: f64,
        gpu: &HashMap<u32, u8>,
    ) -> Vec<Value> {
        let old = std::mem::take(&mut self.processes);
        fs::read_dir("/proc").into_iter().flatten().flatten().filter_map(|entry| {
            let pid = entry.file_name().to_str()?.parse::<u32>().ok()?;
            let path = entry.path();
            let stat = fs::read(path.join("stat")).ok()?;
            let stat = String::from_utf8_lossy(&stat);
            let (name, ticks, start) = process_stat(&stat)?;
            let status = fs::read(path.join("status")).ok()?;
            let status = String::from_utf8_lossy(&status);
            let uid = field(&status, "Uid:").and_then(|n| n.try_into().ok());
            let ram = field(&status, "VmRSS:").and_then(|kb| kb.checked_mul(1024));
            let cgroup = fs::read_to_string(path.join("cgroup")).unwrap_or_default();
            let io = process_io(&path);
            let key = (pid, start);
            self.processes.insert(key, (ticks, io));
            let prev = old.get(&key);
            let cpu = percent(prev.and_then(|p| ticks.checked_sub(p.0)), total);
            let [read, write] = io.map_or([None; 2], |now| rates(now, prev.and_then(|p| p.1), seconds));
            Some(json!({"pid":pid, "start":start, "name":name, "group":group(cgroup.trim(), uid), "app":app_unit(cgroup.trim()).and_then(app_name), "cpu":cpu, "gpu":gpu.get(&pid), "ram":ram, "read":read, "write":write}))
        }).collect()
    }

    fn sample(&mut self, graphs_only: bool) -> Value {
        let now = Instant::now();
        let seconds = self
            .at
            .replace(now)
            .map_or(0.0, |at| now.duration_since(at).as_secs_f64());
        let ticks = cpu_ticks();
        let previous = std::mem::replace(&mut self.cpu, ticks);
        let total = ticks.and_then(|t| t[0].checked_sub(previous?[0]));
        #[cfg(not(windows))]
        let idle = ticks.and_then(|t| t[1].checked_sub(previous?[1]));
        #[cfg(not(windows))]
        let cpu = percent(total.and_then(|n| n.checked_sub(idle?)), total);
        #[cfg(windows)]
        let cpu = {
            self.system.refresh_cpu_usage();
            // The first reading has no interval to compare against.
            (seconds > 0.0).then(|| f64::from(self.system.global_cpu_usage()))
        };
        let disk = disk_io();
        let net = network();
        let [read, write] = aggregate(&disk, &self.disk, seconds);
        let [rx, tx] = aggregate(&net, &self.net, seconds);
        self.disk = disk;
        self.net = net;
        // Never divide process counters spanning fullscreen by a single sample interval.
        let gpu = gpu(graphs_only);
        let processes = if graphs_only {
            self.processes.clear();
            None
        } else {
            Some(self.processes(total, seconds, &gpu.by_pid))
        };
        let system = &mut self.system;
        system.refresh_memory();
        system.refresh_cpu_frequency();
        let cpus = system.cpus();
        let frequency = cpus
            .iter()
            .map(|c| c.frequency())
            .filter(|n| *n > 0)
            .collect::<Vec<_>>();
        let mut report = json!({
            "cpu": cpu, "cpuTemp": cpu_temp(), "gpu": gpu.usage, "gpuTemp": gpu.temp,
            "vram": gpu.vram, "totalVram": gpu.total_vram, "ram": system.used_memory(), "totalRam": system.total_memory(),
            "read": read, "write": write, "rx": rx, "tx": tx, "uptime": System::uptime(),
            "cpuName": cpus.first().map(|c| c.brand()).filter(|s| !s.is_empty()), "gpuName": gpu.name,
            "frequency": frequency.iter().sum::<u64>().checked_div(frequency.len() as u64),
            "interfaces": self.net.keys().collect::<Vec<_>>(),
        });
        if let Some(processes) = processes {
            report["processes"] = Value::Array(processes);
            report["disks"] = Value::Array(crate::be::utils::mounted_storage(true));
            report["host"] = json!(System::host_name());
            report["os"] = json!(System::long_os_version());
            report["kernel"] = json!(System::kernel_version());
            report["cores"] = json!(system.physical_core_count());
            report["threads"] = json!(cpus.len());
        }
        report
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn rates_require_comparable_counters() {
        assert_eq!(rates([100, 200], None, 1.0), [None; 2]);
        assert_eq!(rates([100, 200], Some([99, 201]), 0.5), [Some(2.0), None]);
        let before = Devices::from([("a".into(), [0, 2]), ("b".into(), [1, 3])]);
        let mut after = Devices::from([("a".into(), [8, 2])]);
        assert_eq!(aggregate(&after, &before, 2.0), [None; 2]);
        after.insert("b".into(), [3, 3]);
        assert_eq!(aggregate(&after, &before, 2.0), [Some(5.0), Some(0.0)]);
    }

    #[test]
    fn process_cpu_uses_ticks_across_all_threads() {
        let stat = "7 (foo ) bar) S 4 5 6 7 8 9 10 11 12 13 80 20 16 17 18 19 20 21 1234 23";
        assert_eq!(process_stat(stat), Some(("foo ) bar", 100, 1234)));
        assert_eq!(percent(Some(100), Some(800)), Some(12.5));
        assert_eq!(percent(Some(101), Some(100)), Some(100.0));
        assert_eq!(percent(Some(0), Some(0)), None);
    }

    #[test]
    fn groups_scopes_and_falls_back_to_uid() {
        assert_eq!(
            group(
                "0::/user.slice/app.slice/app-org.editor-42.scope/child",
                Some(1000)
            ),
            "apps"
        );
        assert_eq!(
            group("0::/user.slice/app.slice/dbus.service", Some(1000)),
            "background"
        );
        assert_eq!(group("0::/system.slice/web.service", Some(1001)), "system");
        assert_eq!(group("", Some(0)), "system");
        assert_eq!(group("", Some(1000)), "background");
        assert_eq!(
            group("0::/app.slice/flatpak-session-helper.service", Some(1000)),
            "background"
        );
        for (unit, name) in [
            ("app-flatpak-org.mozilla.firefox-123.scope", "firefox"),
            ("app-gnome-google\\x2dchrome-42.scope", "google-chrome"),
            ("app-dev.zed.Zed@a1b2.service", "Zed"),
            ("snap.code.code-1f2e.scope", "code"),
        ] {
            assert_eq!(app_name(unit).as_deref(), Some(name));
        }
    }

    #[test]
    fn pmon_reads_sm_usage_and_skips_unavailable_rows() {
        let rows = "# gpu pid type sm mem
0 42 C+G 24 7
0 43 G - 1
0 44 C 0 3
0 45 G 101 1";
        assert_eq!(parse_pmon(rows), HashMap::from([(42, 24), (44, 0)]));
    }

    #[test]
    fn nvidia_line_keeps_unsupported_fields_null() {
        let gpu = nvidia("24, 2347, 8192, 46, NVIDIA GeForce RTX 3070").unwrap();
        assert_eq!((gpu.usage, gpu.temp), (Some(24), Some(46.0)));
        assert_eq!(gpu.total_vram, Some(8 << 30));
        assert_eq!(gpu.name.as_deref(), Some("NVIDIA GeForce RTX 3070"));
        let gpu = nvidia("[N/A], [N/A], 8192, [N/A], X").unwrap();
        assert_eq!((gpu.usage, gpu.vram, gpu.temp), (None, None, None));
        assert_eq!(gpu.total_vram, Some(8 << 30));
    }

    #[cfg(target_os = "linux")]
    #[test]
    fn process_actions_reject_stale_targets_and_signal_only_test_children() {
        use std::os::unix::process::ExitStatusExt;
        for (action, signal) in [("end", 15), ("force", 9)] {
            let mut child = Command::new("sleep").arg("3").spawn().unwrap();
            let pid = child.id();
            let stat = fs::read_to_string(format!("/proc/{pid}/stat")).unwrap();
            let start = process_stat(&stat).unwrap().2;
            assert!(process_action(action, &json!([[pid, start + 1]]).to_string()).is_err());
            assert!(child.try_wait().unwrap().is_none());
            process_action(action, &json!([[pid, start]]).to_string()).unwrap();
            assert_eq!(child.wait().unwrap().signal(), Some(signal));
        }
    }

    #[cfg(target_os = "linux")]
    #[test]
    fn graph_sampling_skips_processes_and_resets_rates() {
        let mut monitor = Monitor::default();
        monitor.sample(false);
        let graph = monitor.sample(true);
        assert!(monitor.processes.is_empty());
        assert!(graph.get("processes").is_none() && graph.get("disks").is_none());
        assert!(graph["totalRam"].is_number());
        let resumed = monitor.sample(false);
        let rows = resumed["processes"].as_array().unwrap();
        assert!(!rows.is_empty());
        assert!(
            rows.iter()
                .all(|p| p["cpu"].is_null() && p["read"].is_null())
        );
    }

    #[cfg(any(target_os = "linux", windows))]
    #[test]
    fn report_contract() {
        let mut monitor = Monitor::default();
        let first = monitor.sample(false);
        let keys = [
            "cpu",
            "cpuTemp",
            "gpu",
            "gpuTemp",
            "vram",
            "totalVram",
            "ram",
            "totalRam",
            "read",
            "write",
            "rx",
            "tx",
            "uptime",
            "host",
            "os",
            "kernel",
            "cpuName",
            "gpuName",
            "cores",
            "threads",
            "frequency",
            "disks",
            "interfaces",
            "processes",
        ];
        assert_eq!(first.as_object().unwrap().len(), keys.len());
        assert!(keys.iter().all(|key| first.get(key).is_some()));
        for key in ["cpu", "read", "write", "rx", "tx"] {
            assert!(first[key].is_null());
        }
        std::thread::sleep(std::time::Duration::from_millis(500));
        let second = monitor.sample(false);
        let me = second["processes"]
            .as_array()
            .unwrap()
            .iter()
            .find(|p| p["pid"] == std::process::id())
            .unwrap();
        assert_eq!(me.as_object().unwrap().len(), 10);
        assert!(me["ram"].as_u64().unwrap() > 0);
        assert!(!me["cpu"].is_null() && !second["cpu"].is_null());
        assert!(matches!(
            me["group"].as_str(),
            Some("apps" | "background" | "system")
        ));
        for metric in [&second["cpu"], &second["gpu"], &me["cpu"], &me["gpu"]] {
            assert!(metric.is_null() || (0.0..=100.0).contains(&metric.as_f64().unwrap()));
        }
    }
}
