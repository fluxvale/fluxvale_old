use serde::{Deserialize, Serialize};
use std::collections::{HashMap, HashSet};
use std::fs;
use std::path::Path;
use std::time::SystemTime;

#[derive(Debug, Deserialize)]
struct ExcoverallsFile {
    name: String,
    #[allow(dead_code)]
    source: String,
    coverage: Vec<Option<i64>>,
}

#[derive(Debug, Deserialize)]
struct ExcoverallsReport {
    source_files: Vec<ExcoverallsFile>,
}

#[derive(Debug, Deserialize)]
struct Position {
    line: usize,
}

#[derive(Debug, Deserialize)]
struct LocSpan {
    start: Position,
}

#[derive(Debug, Deserialize)]
struct BranchEntry {
    loc: Option<LocSpan>,
    line: Option<usize>,
}

#[derive(Debug, Deserialize)]
struct VitestCoverageFile {
    #[allow(dead_code)]
    path: String,
    #[serde(default)]
    s: HashMap<String, i64>,
    #[serde(default)]
    #[allow(dead_code)]
    f: HashMap<String, i64>,
    #[serde(default)]
    b: HashMap<String, Vec<i64>>,
    #[serde(default, rename = "statementMap")]
    statement_map: HashMap<String, LocSpan>,
    #[serde(default, rename = "branchMap")]
    branch_map: HashMap<String, BranchEntry>,
}

#[derive(Debug, Deserialize, Serialize)]
struct CoverageBaseline {
    platform: Option<f64>,
    web: Option<f64>,
}

fn extract_platform_coverage() -> Result<f64, String> {
    let path = "apps/platform/cover/excoveralls.json";
    if !Path::new(path).exists() {
        return Err(format!("Platform coverage file not found: {}", path));
    }

    let content = fs::read_to_string(path).map_err(|e| e.to_string())?;
    let report: ExcoverallsReport = serde_json::from_str(&content).map_err(|e| e.to_string())?;

    let mut total = 0;
    let mut covered = 0;

    for file in &report.source_files {
        for hit in &file.coverage {
            if let Some(h) = hit {
                total += 1;
                if *h > 0 {
                    covered += 1;
                }
            }
        }
    }

    if total == 0 {
        return Ok(0.0);
    }

    Ok((covered as f64 / total as f64) * 100.0)
}

fn extract_web_coverage() -> Result<f64, String> {
    let path = "apps/web/coverage/coverage-final.json";
    if !Path::new(path).exists() {
        return Err(format!("Web coverage file not found: {}", path));
    }

    let content = fs::read_to_string(path).map_err(|e| e.to_string())?;
    let files: HashMap<String, VitestCoverageFile> =
        serde_json::from_str(&content).map_err(|e| e.to_string())?;

    let mut total_s = 0;
    let mut found_s = 0;
    let mut total_f = 0;
    let mut found_f = 0;
    let mut total_b = 0;
    let mut found_b = 0;

    for (_, file_data) in files {
        for (_, hits) in &file_data.s {
            total_s += 1;
            if *hits > 0 {
                found_s += 1;
            }
        }

        for (_, hits) in &file_data.f {
            total_f += 1;
            if *hits > 0 {
                found_f += 1;
            }
        }

        for (_, branches) in &file_data.b {
            for hit in branches {
                total_b += 1;
                if *hit > 0 {
                    found_b += 1;
                }
            }
        }
    }

    if total_s == 0 || total_f == 0 || total_b == 0 {
        return Ok(0.0);
    }

    let s_pct = found_s as f64 / total_s as f64;
    let f_pct = found_f as f64 / total_f as f64;
    let b_pct = found_b as f64 / total_b as f64;

    // Weighted: 50% statements, 30% functions, 20% branches
    Ok((s_pct * 0.5 + f_pct * 0.3 + b_pct * 0.2) * 100.0)
}

/// Lines (per absolute file path) that are uncovered in the web coverage report
/// — statement hits == 0, or any branch-location hit == 0.
fn web_uncovered_lines() -> Result<HashMap<String, HashSet<usize>>, String> {
    let path = "apps/web/coverage/coverage-final.json";
    if !Path::new(path).exists() {
        return Err(format!("Web coverage file not found: {}", path));
    }
    let content = fs::read_to_string(path).map_err(|e| e.to_string())?;
    let files: HashMap<String, VitestCoverageFile> =
        serde_json::from_str(&content).map_err(|e| e.to_string())?;

    let mut out: HashMap<String, HashSet<usize>> = HashMap::new();
    for (file_path, data) in &files {
        let mut lines: HashSet<usize> = HashSet::new();
        // Uncovered statements
        for (id, hits) in &data.s {
            if let Some(span) = data.statement_map.get(id).filter(|_| *hits == 0) {
                lines.insert(span.start.line);
            }
        }
        // Uncovered branch locations (a branch group with any 0 hit)
        for (id, hits) in &data.b {
            if let Some(entry) = data.branch_map.get(id).filter(|_| hits.contains(&0)) {
                let line = entry
                    .loc
                    .as_ref()
                    .map(|l| l.start.line)
                    .or(entry.line)
                    .unwrap_or(0);
                if line > 0 {
                    lines.insert(line);
                }
            }
        }
        if !lines.is_empty() {
            out.insert(file_path.clone(), lines);
        }
    }
    Ok(out)
}

/// Lines (per excoveralls file name) that are uncovered in the platform
/// coverage report — coverage hit count == 0 (Some(0)). File names are
/// relative to apps/platform/ (e.g. "lib/flux_vale/seeds.ex"), so callers
/// must match them as suffixes of the repo-relative added-line paths.
fn platform_uncovered_lines() -> Result<HashMap<String, HashSet<usize>>, String> {
    let path = "apps/platform/cover/excoveralls.json";
    if !Path::new(path).exists() {
        return Err(format!("Platform coverage file not found: {}", path));
    }
    let content = fs::read_to_string(path).map_err(|e| e.to_string())?;
    let report: ExcoverallsReport = serde_json::from_str(&content).map_err(|e| e.to_string())?;

    let mut out: HashMap<String, HashSet<usize>> = HashMap::new();
    for file in &report.source_files {
        let mut lines: HashSet<usize> = HashSet::new();
        for (i, hit) in file.coverage.iter().enumerate() {
            // coverage[i] corresponds to 1-indexed line i+1; Some(0) = uncovered.
            if let Some(0) = hit {
                lines.insert(i + 1);
            }
        }
        if !lines.is_empty() {
            out.insert(file.name.clone(), lines);
        }
    }
    Ok(out)
}

/// If the platform coverage report exists but is older than the newest `.ex`/
/// `.exs` under `apps/platform/{lib,test}`, the report is stale (coveralls was
/// not re-run after the last source edit) and its patch-coverage result cannot
/// be trusted. Returns a human-readable reason in that case, else `None`.
///
/// This guards against the failure mode where an agent runs coveralls from the
/// wrong directory (or a chained `mix format && coveralls` short-circuits), so
/// the gate reads a stale `excoveralls.json` and prints a false
/// "Patch: no uncovered added lines". A stale report now blocks the commit.
fn platform_report_stale() -> Option<String> {
    let report_path = Path::new("apps/platform/cover/excoveralls.json");
    let report_mtime = fs::metadata(report_path).ok()?.modified().ok()?;

    let mut newest_source: Option<SystemTime> = None;
    for dir in ["apps/platform/lib", "apps/platform/test"] {
        newest_source_mtime(Path::new(dir), &["ex", "exs"], &mut newest_source);
    }

    match newest_source {
        Some(src) if src > report_mtime => Some(
            "apps/platform/cover/excoveralls.json predates the newest source file. \
             Re-run `MIX_ENV=test mix coveralls.json` from apps/platform before trusting coverage."
                .to_string(),
        ),
        _ => None,
    }
}

/// If the web coverage report exists but is older than the newest `.ts`/`.tsx`
/// under `apps/web/src`, the report is stale (test:coverage was not re-run after
/// the last source edit) and its patch-coverage result cannot be trusted.
/// Returns a human-readable reason in that case, else `None`.
fn web_report_stale() -> Option<String> {
    let report_path = Path::new("apps/web/coverage/coverage-final.json");
    let report_mtime = fs::metadata(report_path).ok()?.modified().ok()?;

    let mut newest_source: Option<SystemTime> = None;
    newest_source_mtime(
        Path::new("apps/web/src"),
        &["ts", "tsx"],
        &mut newest_source,
    );

    match newest_source {
        Some(src) if src > report_mtime => Some(
            "apps/web/coverage/coverage-final.json predates the newest source file. \
             Re-run `npm run test:coverage` from apps/web before trusting coverage."
                .to_string(),
        ),
        _ => None,
    }
}

/// Recursively records the newest mtime among files with the given extensions
/// under `dir`.
fn newest_source_mtime(dir: &Path, extensions: &[&str], newest: &mut Option<SystemTime>) {
    let Ok(entries) = fs::read_dir(dir) else {
        return;
    };
    for entry in entries.flatten() {
        let path = entry.path();
        if path.is_dir() {
            newest_source_mtime(&path, extensions, newest);
        } else if path
            .extension()
            .is_some_and(|e| extensions.iter().any(|ext| e == *ext))
            && let Ok(m) = fs::metadata(&path).and_then(|m| m.modified())
            && newest.is_none_or(|n| m > n)
        {
            *newest = Some(m);
        }
    }
}
/// Returns Ok(empty) if origin/main is unavailable (so the caller can skip).
fn diff_added_lines() -> Result<HashMap<String, HashSet<usize>>, String> {
    // Verify origin/main exists; if not, treat as "nothing to compare".
    let verify = std::process::Command::new("git")
        .args(["rev-parse", "--verify", "origin/main"])
        .output()
        .map_err(|e| e.to_string())?;
    if !verify.status.success() {
        return Ok(HashMap::new());
    }

    let out = std::process::Command::new("git")
        // Empty src/dst prefixes so paths are bare (the repo sets
        // diff.mnemonicprefix, which would otherwise yield `w/…`/`i/…` prefixes
        // that don't match the coverage report's paths).
        .args([
            "diff",
            "origin/main",
            "-U0",
            "--no-color",
            "--src-prefix=",
            "--dst-prefix=",
        ])
        .output()
        .map_err(|e| e.to_string())?;
    let text = String::from_utf8_lossy(&out.stdout);

    let mut map: HashMap<String, HashSet<usize>> = HashMap::new();
    let mut file: Option<String> = None;
    let mut new_line: usize = 0;
    for line in text.lines() {
        if line.starts_with("diff --git") {
            new_line = 0;
        } else if let Some(rest) = line.strip_prefix("+++ ") {
            let p = rest.trim().to_string();
            file = if p == "/dev/null" { None } else { Some(p) };
        } else if line.starts_with("@@") {
            // Hunk header: `@@ -a,b +c,d @@` — parse the `+c` start line.
            if let Some(plus_idx) = line.find(" +") {
                let after = &line[plus_idx + 2..];
                let num: String = after.chars().take_while(|c| c.is_ascii_digit()).collect();
                if let Ok(c) = num.parse::<usize>() {
                    new_line = c;
                }
            }
        } else if line.starts_with('+') {
            // Added line — record it at the current new-line, then advance.
            if let Some(f) = &file {
                map.entry(f.clone()).or_default().insert(new_line);
            }
            new_line += 1;
        } else if line.starts_with('-') {
            // Removed line — does not advance the new-file line counter.
        }
    }
    Ok(map)
}

enum PatchCoverage {
    Clean,
    Skipped(String),
    Stale(String),
    Uncovered(Vec<(String, usize)>),
}

/// Intersect uncovered lines (web + platform) with added lines on the branch.
fn check_patch_coverage() -> PatchCoverage {
    let added = match diff_added_lines() {
        Ok(m) => m,
        Err(_) => return PatchCoverage::Skipped("could not run git diff".to_string()),
    };
    if added.is_empty() {
        return PatchCoverage::Skipped("no diff vs origin/main".to_string());
    }

    let mut misses: Vec<(String, usize)> = Vec::new();
    let mut checked_at_least_one = false;

    // Web patch coverage: vitest paths are absolute, added-line paths are
    // repo-relative, so match abs.ends_with(rel).
    //
    // If the diff touches web source but the coverage report predates the
    // newest source file, the report is stale and the patch result is
    // untrustworthy — refuse to report Clean (see web_report_stale).
    // Only block on a stale report when the diff actually contains web
    // *source* the patch check would consult (src/ modules). A
    // config/docs-only web diff can't affect the patch result, so
    // an unrelated stale report shouldn't block it.
    let has_web_diff = added.keys().any(|p| p.starts_with("apps/web/src/"));
    match web_uncovered_lines() {
        Ok(uncovered) => {
            if has_web_diff && let Some(reason) = web_report_stale() {
                return PatchCoverage::Stale(reason);
            }
            checked_at_least_one = true;
            for (rel, lines) in &added {
                for (abs, uncov) in &uncovered {
                    if abs.ends_with(rel.as_str()) {
                        for ln in lines {
                            if uncov.contains(ln) {
                                misses.push((rel.clone(), *ln));
                            }
                        }
                    }
                }
            }
        }
        Err(_) => {} // skip web if no coverage report
    }

    // Platform patch coverage: excoveralls names are relative to apps/platform/
    // (e.g. "lib/flux_vale/seeds.ex"), added-line paths are repo-relative
    // (e.g. "apps/platform/lib/flux_vale/seeds.ex"), so match rel.ends_with(name).
    //
    // If the diff touches platform source but the coverage report predates the
    // newest source file, the report is stale and the patch result is
    // untrustworthy — refuse to report Clean (see platform_report_stale).
    // Only block on a stale report when the diff actually contains platform
    // *source* the patch check would consult (lib/ or test/ modules). A
    // mix.exs/config/docs-only platform diff can't affect the patch result, so
    // an unrelated stale report shouldn't block it.
    let has_platform_diff = added
        .keys()
        .any(|p| p.starts_with("apps/platform/lib/") || p.starts_with("apps/platform/test/"));
    match platform_uncovered_lines() {
        Ok(uncovered) => {
            if has_platform_diff && let Some(reason) = platform_report_stale() {
                return PatchCoverage::Stale(reason);
            }
            checked_at_least_one = true;
            for (rel, lines) in &added {
                for (cov_name, uncov) in &uncovered {
                    if rel.ends_with(cov_name.as_str()) {
                        for ln in lines {
                            if uncov.contains(ln) {
                                misses.push((rel.clone(), *ln));
                            }
                        }
                    }
                }
            }
        }
        Err(_) => {} // skip platform if no coverage report
    }

    if !checked_at_least_one {
        return PatchCoverage::Skipped("no coverage reports found".to_string());
    }

    misses.sort();
    misses.dedup();
    if misses.is_empty() {
        PatchCoverage::Clean
    } else {
        PatchCoverage::Uncovered(misses)
    }
}

fn load_baseline() -> Result<CoverageBaseline, String> {
    let path = ".coverage-baseline.json";
    if !Path::new(path).exists() {
        return Ok(CoverageBaseline {
            platform: None,
            web: None,
        });
    }

    let content = fs::read_to_string(path).map_err(|e| e.to_string())?;
    let baseline: CoverageBaseline = serde_json::from_str(&content).map_err(|e| e.to_string())?;
    Ok(baseline)
}

fn save_baseline(baseline: &CoverageBaseline) -> Result<(), String> {
    let content = serde_json::to_string_pretty(baseline).map_err(|e| e.to_string())?;
    fs::write(".coverage-baseline.json", content).map_err(|e| e.to_string())?;
    Ok(())
}

fn check_branch_safety() -> Result<(), String> {
    let output = std::process::Command::new("git")
        .args(["branch", "--show-current"])
        .output()
        .map_err(|e| e.to_string())?;

    let branch = String::from_utf8_lossy(&output.stdout).trim().to_string();

    if branch == "main" {
        return Err("ERROR: Currently on main branch. Create a feature branch first.".to_string());
    }

    println!("✅ Branch: {} (not main)", branch);
    Ok(())
}

fn generate_report(
    platform: Option<f64>,
    web: Option<f64>,
    baseline: &CoverageBaseline,
    patch: &PatchCoverage,
) {
    println!("\n=== Precommit Guard Report ===\n");

    if let Some(p) = platform {
        // When no baseline exists we CAN'T compare against main, so a green
        // delta would be a lie. Print ℹ️ (not ✅) with a bootstrap hint. The
        // verdict below stays non-blocking in this case — can't compare →
        // don't block — it just no longer fakes a passed check.
        match baseline.platform {
            Some(b) => {
                let delta = p - b;
                let status = if delta < -0.01 { "❌" } else { "✅" };
                println!(
                    "{} Platform: {:.2}% (main: {:.2}%, delta: {:+.2}%)",
                    status, p, b, delta
                );
            }
            None => {
                println!(
                    "ℹ️  Platform: {:.2}% (no baseline — run with --save-baseline against main to enable delta comparison; not blocking)",
                    p
                );
            }
        }
    }

    if let Some(w) = web {
        match baseline.web {
            Some(b) => {
                let delta = w - b;
                let status = if delta < -0.01 { "❌" } else { "✅" };
                println!(
                    "{} Web: {:.2}% (main: {:.2}%, delta: {:+.2}%)",
                    status, w, b, delta
                );
            }
            None => {
                println!(
                    "ℹ️  Web: {:.2}% (no baseline — run with --save-baseline against main to enable delta comparison; not blocking)",
                    w
                );
            }
        }
    }

    let platform_ok = match (platform, baseline.platform) {
        (Some(p), Some(b)) => p >= b - 0.01,
        (Some(_), None) => true,
        _ => true,
    };

    let web_ok = match (web, baseline.web) {
        (Some(w), Some(b)) => w >= b - 0.01,
        (Some(_), None) => true,
        _ => true,
    };

    // Patch coverage — uncovered added lines on this branch. `None` means the
    // patch check passed (or was skipped); `Some(reason)` blocks the commit.
    let patch_reason: Option<&str> = match patch {
        PatchCoverage::Clean => {
            println!("✅ Patch: no uncovered added lines");
            None
        }
        PatchCoverage::Skipped(reason) => {
            println!("⏭️  Patch: skipped ({})", reason);
            None
        }
        PatchCoverage::Stale(reason) => {
            println!("⚠️  Patch: stale coverage report — {}", reason);
            Some("stale coverage report — re-run coveralls")
        }
        PatchCoverage::Uncovered(misses) => {
            println!("❌ Patch: {} uncovered added line(s):", misses.len());
            for (file, line) in misses {
                println!("       {}:{}", file, line);
            }
            Some("uncovered patch lines")
        }
    };

    let mut reasons: Vec<&str> = Vec::new();
    if !platform_ok {
        reasons.push("coverage regression (platform)");
    }
    if !web_ok {
        reasons.push("coverage regression (web)");
    }
    if let Some(reason) = patch_reason {
        reasons.push(reason);
    }

    if reasons.is_empty() {
        println!("\n✅ VERDICT: READY TO COMMIT");
    } else {
        println!("\n❌ VERDICT: BLOCKED — {}", reasons.join("; "));
        std::process::exit(1);
    }
}

fn main() {
    let args: Vec<String> = std::env::args().collect();

    if args.len() > 1 && args[1] == "--save-baseline" {
        let platform = extract_platform_coverage().ok();
        let web = extract_web_coverage().ok();

        let baseline = CoverageBaseline { platform, web };
        save_baseline(&baseline).unwrap();
        println!("✅ Coverage baseline saved");
        return;
    }

    // Check branch safety
    if let Err(e) = check_branch_safety() {
        eprintln!("{}", e);
        std::process::exit(1);
    }

    // Extract current coverage
    let platform = extract_platform_coverage().ok();
    let web = extract_web_coverage().ok();

    // Load baseline
    let baseline = load_baseline().unwrap_or(CoverageBaseline {
        platform: None,
        web: None,
    });

    // Patch coverage (added-but-uncovered lines vs origin/main)
    let patch = check_patch_coverage();

    // Generate report
    generate_report(platform, web, &baseline, &patch);
}
