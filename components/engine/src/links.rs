//! The networks this PC knows: Wi-Fi, cable and private ones. NetworkManager keeps them.
//!
//!   shell-links get                     all of them, as JSON
//!   shell-links auto ID on|off          whether it connects by itself
//!   shell-links forget ID
//!   shell-links given ID                the network gives this PC its address (the usual way)
//!   shell-links fixed ID ADDRESS/SIZE GATEWAY DNS     an address of one's own
//!   shell-links import                  asks for the file of a private network and adds it
mod json;
mod settings;

use json::quoted;
use settings::{bare, run, variable, wait};
use std::env;
use std::net::Ipv4Addr;
use std::process::ExitCode;
use std::time::Duration;

/// Somebody may have to find and type a password.
const LONG: Duration = Duration::from_secs(300);

fn is_id(id: &str) -> bool {
    id.len() == 36 && id.chars().all(|one| one.is_ascii_hexdigit() || one == '-')
}

fn kind(name: &str) -> Option<&'static str> {
    match name {
        "802-11-wireless" => Some("wifi"),
        "802-3-ethernet" => Some("cable"),
        "vpn" | "wireguard" => Some("private"),
        "gsm" | "cdma" => Some("mobile"),
        // The PC's own inner ones are nobody's business here.
        _ => None,
    }
}

/// "IP4.DNS[1]:1.1.1.1" under the name "IP4.DNS": the first one counts.
fn first(text: &str, name: &str) -> String {
    text.lines().filter_map(|line| line.split_once(':')).find(|one| one.0.split('[').next() == Some(name)).map_or(String::new(), |one| bare(one.1))
}

fn everything() -> String {
    let (_, text) = run(&["nmcli", "-t", "-f", "UUID,TYPE,AUTOCONNECT,ACTIVE,NAME", "connection", "show"]);
    let found: Vec<String> = text.lines().filter_map(|line| {
        let parts: Vec<&str> = line.splitn(5, ':').collect();
        let [id, form, auto, active, name] = parts[..] else { return None };
        let kind = kind(form)?;
        let on = active == "yes";
        // Only for those in use; asking about all of them would take long.
        let more = if on { run(&["nmcli", "-t", "-f", "ipv4.method,IP4", "connection", "show", "uuid", id]).1 } else { String::new() };
        Some(format!(
            "{{\"id\":{},\"name\":{},\"kind\":\"{kind}\",\"auto\":{},\"on\":{on},\"fixed\":{},\"address\":{},\"gateway\":{},\"dns\":{}}}",
            quoted(id), quoted(&bare(name)), auto == "yes", first(&more, "ipv4.method") == "manual",
            quoted(&first(&more, "IP4.ADDRESS")), quoted(&first(&more, "IP4.GATEWAY")), quoted(&first(&more, "IP4.DNS"))
        ))
    }).collect();
    format!("[{}]", found.join(","))
}

fn is_place(text: &str) -> bool {
    text.parse::<Ipv4Addr>().is_ok_and(|one| !one.is_unspecified() && !one.is_loopback() && !one.is_broadcast() && !one.is_multicast())
}

fn is_address(text: &str) -> bool {
    text.split_once('/').is_some_and(|(place, size)| is_place(place) && size.parse::<u8>().is_ok_and(|size| (1..=30).contains(&size)))
}

/// Changes one and, when it is in use, lets it count at once.
fn modify(id: &str, more: &[&str]) -> bool {
    let mut all = vec!["nmcli", "connection", "modify", "uuid", id];
    all.extend(more);
    if !wait(&all, LONG).0 {
        return false;
    }
    let used = run(&["nmcli", "-t", "-f", "UUID", "connection", "show", "--active"]).1.lines().any(|one| one == id);
    !used || wait(&["nmcli", "connection", "up", "uuid", id], Duration::from_secs(60)).0
}

fn import() -> bool {
    let (good, path) = wait(&["kdialog", "--title", "File of the private network", "--getopenfilename", &variable("HOME", "/"), "*.conf *.ovpn"], Duration::from_secs(86400));
    // Nothing chosen is no mistake.
    if !good || path.is_empty() {
        return true;
    }
    let kind = if path.ends_with(".ovpn") { "openvpn" } else { "wireguard" };
    let (good, said) = wait(&["nmcli", "connection", "import", "type", kind, "file", &path], LONG);
    let id = said.split(['(', ')']).find(|one| is_id(one));
    // A new one must not switch itself on before the user wants it.
    if let Some(id) = id {
        run(&["nmcli", "connection", "modify", "uuid", id, "connection.autoconnect", "no"]);
        run(&["nmcli", "connection", "down", "uuid", id]);
    }
    good
}

fn main() -> ExitCode {
    let words: Vec<String> = env::args().skip(1).collect();
    let good = match words.iter().map(String::as_str).collect::<Vec<_>>()[..] {
        ["get"] => {
            println!("{}", everything());
            true
        }
        ["auto", id, to @ ("on" | "off")] if is_id(id) => wait(&["nmcli", "connection", "modify", "uuid", id, "connection.autoconnect", if to == "on" { "yes" } else { "no" }], LONG).0,
        ["forget", id] if is_id(id) => wait(&["nmcli", "connection", "delete", "uuid", id], LONG).0,
        // The way first, or the old address would be refused as left over.
        ["given", id] if is_id(id) => modify(id, &["ipv4.method", "auto", "ipv4.gateway", "", "ipv4.addresses", "", "ipv4.dns", ""]),
        ["fixed", id, address, gateway, dns] if is_id(id) && is_address(address) && is_place(gateway) && is_place(dns) => modify(id, &["ipv4.addresses", address, "ipv4.gateway", gateway, "ipv4.dns", dns, "ipv4.method", "manual"]),
        ["import"] => import(),
        _ => {
            eprintln!("Usage: shell-links get | auto ID on|off | forget ID | given ID | fixed ID ADDRESS/SIZE GATEWAY DNS | import");
            return ExitCode::from(2);
        }
    };
    if good { ExitCode::SUCCESS } else { ExitCode::FAILURE }
}

#[cfg(test)]
mod tests {
    use super::{first, is_address, is_place};

    #[test]
    fn addresses() {
        assert!(is_address("192.168.1.20/24") && is_place("192.168.1.1"));
        for bad in ["192.168.1.20", "192.168.1.300/24", "192.168.1.20/99", "0.0.0.0/8", "127.0.0.1/8", "a/24", ""] {
            assert!(!is_address(bad), "{bad}");
        }
    }

    #[test]
    fn reads_the_details() {
        let text = "ipv4.method:manual\nIP4.ADDRESS[1]:10.0.0.2/24\nIP4.GATEWAY:10.0.0.1\nIP4.DNS[1]:1.1.1.1\nIP4.DNS[2]:8.8.8.8";
        assert_eq!((first(text, "ipv4.method").as_str(), first(text, "IP4.ADDRESS").as_str(), first(text, "IP4.DNS").as_str(), first(text, "x").as_str()), ("manual", "10.0.0.2/24", "1.1.1.1", ""));
    }
}
