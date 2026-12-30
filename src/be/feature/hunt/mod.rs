mod apply;
mod scan;
#[cfg(test)]
mod tests;

use qtbridge::{QmlObject, qobject};
use scan::Report;
use serde_json::json;
use std::{
    io,
    sync::{
        Arc, Mutex,
        atomic::{AtomicBool, Ordering},
    },
    time::{Duration, Instant},
};

const QUARANTINE: &str = "fartools-hunt-quarantine";

fn check(flag: &AtomicBool) -> io::Result<()> {
    if flag.load(Ordering::Relaxed) {
        return Err(io::ErrorKind::Interrupted.into());
    }
    Ok(())
}

#[derive(Default)]
pub struct HuntTools {
    cancel_flag: Arc<AtomicBool>,
    snapshot: Option<Report>,
    worker: Arc<Mutex<()>>,
}

#[qobject(Singleton, ConvertToCamelCase)]
impl HuntTools {
    #[qsignal]
    fn finished(&mut self, report: String);
    #[qsignal]
    fn progress(&mut self, update: String);
    #[qsignal]
    fn changed(&mut self, report: String);

    #[qslot]
    fn cancel(&mut self) {
        self.cancel_flag.store(true, Ordering::Relaxed);
        self.snapshot = None;
    }

    #[qslot]
    fn scan(&mut self, request: String) {
        self.start(request, false);
    }

    #[qslot]
    fn apply(&mut self, request: String) {
        self.start(request, true);
    }
}

impl HuntTools {
    fn start(&mut self, input: String, applying: bool) {
        let snapshot = self.snapshot.take();
        self.cancel();
        self.cancel_flag = Arc::default();
        let flag = self.cancel_flag.clone();
        let handle = self.get_thread_handle();
        let worker = self.worker.clone();
        std::thread::spawn(move || {
            let _guard = worker.lock().unwrap_or_else(|e| e.into_inner());
            if check(&flag).is_err() {
                return;
            }
            let mut last_update = Instant::now();
            let progress = |done: usize, total: usize, name: &str| {
                let payload = json!({"done":done,"total":total,"name":name}).to_string();
                let cancelled = flag.clone();
                handle.invoke_mut(move |tools| {
                    if check(&cancelled).is_ok() {
                        tools.progress(payload);
                    }
                });
            };
            let (payload, next) = if applying {
                let mut change = apply::Change::default();
                if let Err(e) = apply::apply(
                    snapshot.as_ref(),
                    &input,
                    &flag,
                    |done, total| {
                        if done == total || done.is_multiple_of(32) {
                            progress(done, total, "");
                        }
                    },
                    &mut change,
                    dirs::data_local_dir(),
                ) {
                    // Mid-batch failures stay errors: their notice names the recovery folder.
                    change.stale = !change.writing && scan::is_stale(&e);
                    change.error = Some(e.to_string());
                }
                (serde_json::to_string(&change).unwrap(), None)
            } else {
                drop(snapshot);
                let start = Instant::now();
                let mut report = scan::scan(&input, &flag, |done, total, name| {
                    // A single full-resolution image can take longer than a batch of small files.
                    if done <= 1
                        || done == total
                        || last_update.elapsed() >= Duration::from_millis(100)
                    {
                        progress(done, total, name);
                        last_update = Instant::now();
                    }
                })
                .unwrap_or_else(|e| Report {
                    error: Some(e.to_string()),
                    ..Report::default()
                });
                report.elapsed_ms = start.elapsed().as_millis();
                let payload = serde_json::to_string(&report).unwrap();
                (payload, report.error.is_none().then_some(report))
            };
            handle.invoke_mut(move |tools| {
                if check(&flag).is_ok() {
                    tools.snapshot = next;
                    if applying {
                        tools.changed(payload);
                    } else {
                        tools.finished(payload);
                    }
                }
            });
        });
    }
}
