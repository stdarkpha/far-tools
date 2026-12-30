mod apply;
mod compare;
#[cfg(test)]
mod tests;

use compare::{Mode, Summary, compare};
use qtbridge::{QmlObject, qobject};
use serde_json::json;
use std::sync::{
    Arc, Mutex,
    atomic::{AtomicBool, Ordering},
};

#[derive(Default)]
pub struct SyncTools {
    cancel_flag: Arc<AtomicBool>,
    snapshot: Option<Summary>,
    worker: Arc<Mutex<()>>,
}

#[qobject(Singleton, ConvertToCamelCase)]
impl SyncTools {
    #[qsignal]
    fn compared(&mut self, report: String);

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
    fn inspect(&mut self, folders: String, quick: bool) {
        self.start(
            folders,
            Some(if quick { Mode::Quick } else { Mode::Inspect }),
        );
    }

    #[qslot]
    fn review(&mut self, folders: String) {
        self.start(folders, Some(Mode::Review));
    }

    #[qslot]
    fn apply_changes(&mut self, request: String) {
        self.start(request, None);
    }
}

impl SyncTools {
    fn start(&mut self, input: String, comparison: Option<Mode>) {
        let snapshot = self.snapshot.take();
        self.cancel();
        self.cancel_flag = Arc::default();
        let flag = self.cancel_flag.clone();
        let handle = self.get_thread_handle();
        let worker = self.worker.clone();
        std::thread::spawn(move || {
            // A rescan must wait for a cancelled writer to clean up its stage.
            let _guard = worker.lock().unwrap_or_else(|e| e.into_inner());
            if flag.load(Ordering::Relaxed) {
                return;
            }
            let progress = |update: serde_json::Value| {
                let cancelled = flag.clone();
                handle.invoke_mut(move |tools| {
                    if !cancelled.load(Ordering::Relaxed) {
                        tools.progress(update.to_string());
                    }
                });
            };
            let result = if let Some(mode) = comparison {
                drop(snapshot);
                let roots = serde_json::from_str::<Vec<String>>(&input).unwrap_or_default();
                compare(&roots, &flag, mode, progress).map(Some)
            } else {
                apply::apply(snapshot.as_ref(), &input, &flag, progress).map(|()| None)
            };
            let (report, snapshot) = match result {
                Ok(Some(summary)) => (
                    serde_json::to_string(&summary).unwrap(),
                    (comparison == Some(Mode::Review)).then_some(summary),
                ),
                Ok(None) => ("{}".into(), None),
                Err(e) => {
                    let stale = comparison.is_none() && apply::is_stale(&e);
                    (
                        json!({"error": e.to_string(), "stale": stale}).to_string(),
                        None,
                    )
                }
            };
            handle.invoke_mut(move |tools| {
                if !flag.load(Ordering::Relaxed) {
                    tools.snapshot = snapshot;
                    if comparison.is_some() {
                        tools.compared(report);
                    } else {
                        tools.changed(report);
                    }
                }
            });
        });
    }
}
