//! What to do with Windows while none of its programs is open.

use std::time::Duration;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Power {
    /// Its saved state is being read. It must not run before that file is gone.
    Waking,
    Running,
    /// Uses no processor time, but still its memory.
    Paused,
    /// Shutting down for good. Never pause it half way.
    Stopping,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Step {
    Nothing,
    Pause,
    /// Write it to disk and give its memory back.
    Save,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Policy {
    pub pause_after: Duration,
    pub save_after: Duration,
}

impl Policy {
    /// From the user's file: "never", or two numbers of seconds.
    pub fn read(text: Option<&str>) -> Option<Self> {
        let usual = Self {
            pause_after: Duration::from_secs(120),
            save_after: Duration::from_secs(720),
        };
        let Some(text) = text.map(str::trim) else { return Some(usual) };
        if text == "never" {
            return None;
        }
        let mut numbers = text.split_whitespace().map(|word| word.parse().map(Duration::from_secs));
        match (numbers.next(), numbers.next()) {
            (Some(Ok(pause_after)), Some(Ok(save_after))) => Some(Self { pause_after, save_after }),
            _ => Some(usual),
        }
    }

    /// `idle`: since the last program closed. `free`: the part of this PC's memory that is free, 0 to 1.
    pub fn step(self, power: Power, idle: Duration, free: f64) -> Step {
        match power {
            Power::Running if idle >= self.pause_after => Step::Pause,
            // Other programs need the memory more.
            Power::Paused if idle >= self.save_after || free < 0.1 => Step::Save,
            _ => Step::Nothing,
        }
    }
}

/// The part of this PC's memory that programs can still get.
pub fn free_memory(meminfo: &str) -> f64 {
    let value = |name: &str| -> Option<f64> {
        meminfo
            .lines()
            .find_map(|line| line.strip_prefix(name)?.split_whitespace().next()?.parse().ok())
    };
    match (value("MemAvailable:"), value("MemTotal:")) {
        (Some(free), Some(all)) if all > 0.0 => free / all,
        _ => 1.0,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn pauses_first_and_saves_later_or_when_memory_is_short() {
        let policy = Policy::read(None).unwrap();
        let step = |power, seconds, free| policy.step(power, Duration::from_secs(seconds), free);
        assert_eq!(step(Power::Running, 60, 0.02), Step::Nothing);
        assert_eq!(step(Power::Running, 120, 0.5), Step::Pause);
        assert_eq!(step(Power::Paused, 200, 0.5), Step::Nothing);
        assert_eq!(step(Power::Paused, 200, 0.05), Step::Save);
        assert_eq!(step(Power::Paused, 720, 0.5), Step::Save);
    }

    #[test]
    fn the_user_can_choose() {
        assert_eq!(Policy::read(Some("never\n")), None);
        assert_eq!(Policy::read(Some("5 9")).unwrap().save_after, Duration::from_secs(9));
        assert_eq!(Policy::read(Some("nonsense")), Policy::read(None));
    }

    #[test]
    fn memory_is_read_from_linux() {
        assert!((free_memory("MemTotal: 1000 kB\nMemFree: 1 kB\nMemAvailable: 250 kB\n") - 0.25).abs() < 0.001);
        assert!((free_memory("") - 1.0).abs() < 0.001);
    }
}
