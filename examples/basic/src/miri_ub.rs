// Copyright (c) 2026 Contributors to the Eclipse Foundation
// SPDX-License-Identifier: Apache-2.0

#[cfg(test)]
mod tests {
    #[test]
    fn rejects_out_of_bounds_pointer_read() {
        let values = [42_u32];
        let pointer = values.as_ptr().wrapping_add(values.len());
        let _value = unsafe { pointer.read() };
    }
}
