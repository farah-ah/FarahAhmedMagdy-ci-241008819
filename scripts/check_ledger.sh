failures=0
check_structure() {
    local dir
    for dir in "batches" "scripts" "tests/sample_batches"; do
        if [[ ! -d "$dir" ]]; then
            echo "FAIL [structure]: Missing directory '$dir'." >&2
            (( failures++ ))
fi
done
    if [[ ! -f "tests/expected_output.txt" ]]; then
        echo "FAIL [structure]: Missing file 'tests/expected_output.txt'." >&2
        (( failures++ ))
fi
}
check_scripts() {
    local script first_line
    for script in scripts/*.sh; do
        [[ -e "$script" ]] || continue
        IFS= read -r first_line < "$script"
        first_line="${first_line%$'\r'}"
        if [[ "$first_line" != "#!/usr/bin/env bash" && "$first_line" != "#!/bin/bash" ]]; then
            echo "FAIL [scripts]: '$script' missing valid bash shebang." >&2
            (( failures++ ))
fi
        if [[ ! -x "$script" ]]; then
            echo "FAIL [scripts]: '$script' is not executable." >&2
            (( failures++ ))
fi
        if ! bash -n "$script"; then
            echo "FAIL [scripts]: Syntax error in '$script'." >&2
            (( failures++ ))
fi
done
}
check_secrets() {
    if grep -rnE --exclude="check_ledger.sh" "(CARD_NUMBER=|CVV=|SECRET_KEY=)" batches/ scripts/ >/dev/null 2>&1; then
        echo "FAIL [secrets]: Potential secret pattern found in batches/ or scripts/." >&2
        (( failures++ ))
fi
}
check_batches() {
    local csv_file line tx_id category status amount extra
    for csv_file in batches/*.csv; do
        [[ -e "$csv_file" ]] || continue
        if [[ ! -s "$csv_file" ]]; then
            echo "FAIL [batches]: '$csv_file' is empty." >&2
            (( failures++ ))
continue
fi
        while IFS=, read -r tx_id category status amount extra || [[ -n "$tx_id" ]]; do
            tx_id="${tx_id%$'\r'}"
            category="${category%$'\r'}"
            status="${status%$'\r'}"
            amount="${amount%$'\r'}"
            extra="${extra%$'\r'}"
            if [[ -z "$tx_id" && -z "$category" && -z "$status" && -z "$amount" && -z "$extra" ]]; then
continue
fi
            if [[ -z "$tx_id" || -z "$category" || -n "$extra" ]]; then
                echo "FAIL [batches]: Invalid column count or empty required field in '$csv_file' (row: '$tx_id,$category,$status,$amount')." >&2
                (( failures++ ))
continue
fi
            if [[ ! "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]]; then
                echo "FAIL [batches]: Invalid status '$status' in '$csv_file' for '$tx_id'." >&2
                (( failures++ ))
fi
            if [[ ! "$amount" =~ ^[0-9]+$ ]]; then
                echo "FAIL [batches]: Invalid amount '$amount' in '$csv_file' for '$tx_id'." >&2
                (( failures++ ))
fi
        done < "$csv_file"
done
}
check_functional_test() {
    if ! diff -u <(./scripts/generate_ledger.sh tests/sample_batches) tests/expected_output.txt; then
        echo "FAIL [functional]: Output for 'tests/sample_batches' does not match 'tests/expected_output.txt'." >&2
        (( failures++ ))
fi
}
check_structure
check_scripts
check_secrets
check_batches
check_functional_test
if (( failures == 0 )); then
    echo "RESULT: ALL CHECKS PASSED!"
exit 0
else
    echo "RESULT: $failures CHECK(S) FAILED!" >&2
exit 1
fi 
