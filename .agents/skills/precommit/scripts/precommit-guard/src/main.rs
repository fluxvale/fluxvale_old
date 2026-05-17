use serde::{Deserialize, Serialize};
use std::collections::HashMap;
use std::fs;
use std::path::Path;

#[derive(Debug, Deserialize)]
struct ExcoverallsFile {
    #[allow(dead_code)]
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
struct VitestCoverageFile {
    #[allow(dead_code)]
    path: String,
    #[serde(default)]
    s: HashMap<String, i64>,
    #[serde(default)]
    f: HashMap<String, i64>,
    #[serde(default)]
    b: HashMap<String, Vec<i64>>,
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
    let files: HashMap<String, VitestCoverageFile> = serde_json::from_str(&content).map_err(|e| e.to_string())?;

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

fn generate_report(platform: Option<f64>, web: Option<f64>, baseline: &CoverageBaseline) {
    println!("\n=== Precommit Guard Report ===\n");

    if let Some(p) = platform {
        let baseline_str = match baseline.platform {
            Some(b) => format!("{:.2}%", b),
            None => "no baseline".to_string(),
        };

        let delta = match baseline.platform {
            Some(b) => p - b,
            None => 0.0,
        };

        let status = if delta < -0.01 {
            "❌"
        } else {
            "✅"
        };

        println!("{} Platform: {:.2}% (main: {}, delta: {:+.2}%)", status, p, baseline_str, delta);
    }

    if let Some(w) = web {
        let baseline_str = match baseline.web {
            Some(b) => format!("{:.2}%", b),
            None => "no baseline".to_string(),
        };

        let delta = match baseline.web {
            Some(b) => w - b,
            None => 0.0,
        };

        let status = if delta < -0.01 {
            "❌"
        } else {
            "✅"
        };

        println!("{} Web: {:.2}% (main: {}, delta: {:+.2}%)", status, w, baseline_str, delta);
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

    if platform_ok && web_ok {
        println!("\n✅ VERDICT: READY TO COMMIT");
    } else {
        println!("\n❌ VERDICT: BLOCKED — Coverage regression detected");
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

    // Generate report
    generate_report(platform, web, &baseline);
}
