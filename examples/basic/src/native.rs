// Copyright (c) 2026 Contributors to the Eclipse Foundation
// SPDX-License-Identifier: Apache-2.0

extern "C" {
    fn native_answer() -> i32;
}

fn main() {
    assert_eq!(unsafe { native_answer() }, 42);
}
