import pytest

from analyze import analyze, count_table


def test_known_table(tmp_path):
    rows = ["gene\tclass"]
    rows += ["MYH7\tpathogenic"] * 3 + ["MYH7\tother"]
    rows += ["MYBPC3\tpathogenic"] + ["MYBPC3\tother"] * 3
    path = tmp_path / "fake.tsv"
    path.write_text("\n".join(rows) + "\n")

    results = analyze(count_table(path))

    assert results["proportions"] == {"MYH7": 0.75, "MYBPC3": 0.25}
    assert results["odds_ratio_MYH7_vs_MYBPC3"] == pytest.approx(9.0)
    assert results["p_value"] == pytest.approx(34 / 70)


def test_missing_gene():
    counts = {"MYH7": {"pathogenic": 1, "other": 1}, "MYBPC3": {"pathogenic": 0, "other": 0}}
    with pytest.raises(ValueError):
        analyze(counts)
