// SPDX-License-Identifier: GPL-3.0-or-later
//! A player without a game, for the tests: `testclient <address> <name>`.
//! Reads one JSON order a line on stdin and writes what the server sends, one
//! JSON line each, on stdout. It runs no client scripts: the test plays them.
//!
//! Uses the platform's network library (GPL-3.0-or-later).

use larp_net::proto::{Carried, Carry, ImpactKind, NO_SEAT};
use larp_net::{Client, Event, Identity, Impact, PlayerState};
use serde_json::{Value, json};
use std::io::BufRead;
use std::sync::mpsc::{TryRecvError, channel};
use std::time::{Duration, Instant};

fn hex(v: &Value) -> u64 {
    v.as_str().and_then(|s| u64::from_str_radix(s, 16).ok()).unwrap_or(0)
}

fn say(v: Value) {
    println!("{v}");
}

fn main() {
    let args: Vec<String> = std::env::args().collect();
    let (addr, name) = (&args[1], &args[2]);
    // The same name is the same player, run after run, when a folder is given.
    let identity = match args.get(3) {
        Some(file) => Identity::load_or_create(std::path::Path::new(file)).expect("key file"),
        None => Identity::generate().expect("a key"),
    };
    let client = Client::connect_build(addr, name, identity, None, Some(larp_net::BUILD)).expect("connect");

    let (tx, orders) = channel::<Value>();
    std::thread::spawn(move || {
        for line in std::io::stdin().lock().lines().map_while(Result::ok) {
            if let Ok(v) = serde_json::from_str(&line) {
                if tx.send(v).is_err() {
                    break;
                }
            }
        }
    });

    let start = Instant::now();
    let mut state = PlayerState { health: 200, ..Default::default() };
    let mut placed = false;
    let mut next = Instant::now();
    loop {
        for e in client.events() {
            match e {
                Event::Connected { id, .. } => say(json!({"event": "connected", "id": id})),
                Event::Refused(why) | Event::Disconnected(why) => {
                    say(json!({"event": "gone", "why": why}));
                    return;
                }
                Event::Script { name, args } => {
                    // Kept down, or let up, by the server: their game says so in its state.
                    if name.ends_with(":attach") && args.first().and_then(|a| a.as_str()) == Some("down") {
                        state.down = args.get(1).and_then(|a| a.as_bool()) == Some(true);
                    }
                    say(json!({"event": "script", "name": name, "args": args}));
                }
                Event::Notice(text) => say(json!({"event": "notice", "text": text})),
                Event::Impact { from, impact } => say(json!({"event": "impact", "from": from, "damage": impact.damage})),
                Event::Object(o) => say(json!({"event": "object", "id": o.id, "owner": o.owner, "model": format!("{:x}", o.model), "pos": o.pos})),
                Event::Removed(id) => say(json!({"event": "removed", "id": id})),
                _ => {}
            }
        }
        loop {
            match orders.try_recv() {
                Ok(o) => match o["do"].as_str().unwrap_or("") {
                    "emit" => client.emit(o["name"].as_str().unwrap_or(""), o["args"].as_array().cloned().unwrap_or_default()),
                    "command" => client.command(o["line"].as_str().unwrap_or("")),
                    "pos" => {
                        for i in 0..3 {
                            state.pos[i] = o["at"][i].as_f64().unwrap_or(0.0) as f32;
                        }
                        placed = true;
                    }
                    "face" => state.heading = o["heading"].as_f64().unwrap_or(0.0) as f32,
                    "hold" => state.weapon = hex(&o["weapon"]),
                    // The gauge of the car they drive, 0 to 1; without `share`, a game that says none.
                    "gauge" => state.fuel = o["share"].as_f64().map(|f| f as f32),
                    "seat" => {
                        state.seat_parent = o["object"].as_u64().unwrap_or(0) as u32;
                        state.seat = o["seat"].as_i64().map_or(NO_SEAT, |s| s as i8);
                        state.vehicle = hex(&o["model"]);
                        let in_one = state.seat_parent != 0;
                        state.flags = if in_one { larp_net::proto::flags::IN_VEHICLE } else { 0 };
                        if in_one && state.seat == -1 {
                            state.flags |= larp_net::proto::flags::DRIVER;
                        }
                    }
                    "died" => client.died(o["killer"].as_u64().map(|k| k as u32), hex(&o["weapon"])),
                    "respawned" => client.respawned(),
                    // A game that says something else than what the server did.
                    "down" => state.down = o["on"].as_bool() == Some(true),
                    // On their shoulders, with the game's own pick-up; without `player`, put down.
                    "carry" => {
                        state.carry = o["player"].as_u64().map(|id| Carry {
                            carried: Carried::Player(id as u32),
                            offset: [0.0, 0.2, 0.6],
                            rotation: [0.0; 3],
                            clip: 0,
                            carrier_clip: 0,
                        });
                    }
                    "hit" => {
                        let kind = if o["kind"] == "melee" { ImpactKind::Melee } else { ImpactKind::Bullet };
                        let target = o["target"].as_u64().unwrap_or(0) as u32;
                        client.impact(Impact::hit(target, kind, 10, hex(&o["weapon"]), state.pos));
                    }
                    "object" => client.send_object_state(o["id"].as_u64().unwrap_or(0) as u32, state),
                    "close" => {
                        client.close();
                        return;
                    }
                    other => say(json!({"event": "bad order", "what": other})),
                },
                Err(TryRecvError::Empty) => break,
                Err(TryRecvError::Disconnected) => {
                    client.close();
                    return;
                }
            }
        }
        if placed && Instant::now() >= next {
            next = Instant::now() + Duration::from_millis(50);
            state.seq += 1;
            state.time = start.elapsed().as_millis() as u32;
            client.send_state(state);
        }
        std::thread::sleep(Duration::from_millis(5));
    }
}
