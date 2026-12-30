from pathlib import Path

from compare import main


def write(d: Path, name: str, prints: list[str]) -> None:
    (d / f"{name}.txt").write_text("".join(f"{i + 1} {p}\n" for i, p in enumerate(prints)))


def test_same_runs_pass(tmp_path: Path) -> None:
    write(tmp_path, "linux", ["aa", "bb"])
    write(tmp_path, "macos", ["aa", "bb"])
    assert main(["", str(tmp_path)]) == 0


def test_divergence_reports_the_first_second(tmp_path: Path, capsys) -> None:
    write(tmp_path, "android", ["aa", "bc", "cc"])
    write(tmp_path, "linux", ["aa", "bb", "cc"])
    assert main(["", str(tmp_path)]) == 1
    assert "from second 2" in capsys.readouterr().out


def test_short_run_fails(tmp_path: Path) -> None:
    write(tmp_path, "ios", ["aa"])
    write(tmp_path, "linux", ["aa", "bb"])
    assert main(["", str(tmp_path)]) == 1


def test_single_run_fails(tmp_path: Path) -> None:
    write(tmp_path, "linux", ["aa"])
    assert main(["", str(tmp_path)]) == 1
