// Copyright (c) 2026 Contributors to the Eclipse Foundation
// SPDX-License-Identifier: Apache-2.0

#[cfg(test)]
mod tests {
    #[test]
    fn interprets_dependency_and_allocation() {
        let values = vec![-1, 0, 1];
        let classes: Vec<_> = values.into_iter().map(basic::classify).collect();
        assert_eq!(classes, ["negative", "zero", "positive"]);
    }
}
