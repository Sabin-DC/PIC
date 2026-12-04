//! Cargo entry point for the local development installer.
use std::process::{self, Command};

fn main() {
    let result = Command::new("bash")
        .arg(concat!(
            env!("CARGO_MANIFEST_DIR"),
            "/scripts/install-local.sh"
        ))
        .args(std::env::args_os().skip(1))
        .status();
    match result {
        Ok(status) => process::exit(status.code().unwrap_or(1)),
        Err(error) => {
            eprintln!("Could not start the PIC installer: {error}");
            process::exit(1);
        }
    }
}
