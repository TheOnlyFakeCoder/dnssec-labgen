use std::fs;
use std::path::Path;

use anyhow::{Context, Result};

struct LabFile {
    path: &'static str,
    content: &'static str,
    executable: bool,
}

const LAB_FILES: &[LabFile] = &[
    LabFile {
        path: "dnssec-lab.sh",
        content: include_str!("../lab-integration/dnssec-lab.sh"),
        executable: true,
    },
    LabFile {
        path: "bin/build-tree.sh",
        content: include_str!("../lab-integration/bin/build-tree.sh"),
        executable: true,
    },
    LabFile {
        path: "bin/sign-zones.sh",
        content: include_str!("../lab-integration/bin/sign-zones.sh"),
        executable: true,
    },
    LabFile {
        path: "bin/lab-ns.sh",
        content: include_str!("../lab-integration/bin/lab-ns.sh"),
        executable: true,
    },
    LabFile {
        path: "bin/test-tree.sh",
        content: include_str!("../lab-integration/bin/test-tree.sh"),
        executable: true,
    },
];

pub fn install(lab_dir: &Path) -> Result<()> {
    let mut changed = 0usize;
    for file in LAB_FILES {
        let path = lab_dir.join(file.path);
        if let Some(parent) = path.parent() {
            fs::create_dir_all(parent)
                .with_context(|| format!("no se pudo crear {}", parent.display()))?;
        }
        let up_to_date = fs::read_to_string(&path)
            .map(|current| current == file.content)
            .unwrap_or(false);
        if !up_to_date {
            fs::write(&path, file.content)
                .with_context(|| format!("no se pudo escribir {}", path.display()))?;
            changed += 1;
        }
        if file.executable {
            set_executable(&path)?;
        }
    }
    if changed > 0 {
        eprintln!("scripts del laboratorio generados en {}", lab_dir.display());
    }
    Ok(())
}

#[cfg(unix)]
fn set_executable(path: &Path) -> Result<()> {
    use std::os::unix::fs::PermissionsExt;

    let permissions = fs::Permissions::from_mode(0o755);
    fs::set_permissions(path, permissions)
        .with_context(|| format!("no se pudo hacer ejecutable {}", path.display()))
}

#[cfg(not(unix))]
fn set_executable(_path: &Path) -> Result<()> {
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn installs_all_scripts_and_is_idempotent() {
        let dir = std::env::temp_dir().join(format!("dnssec-labgen-{}", std::process::id()));
        let _ = fs::remove_dir_all(&dir);

        install(&dir).unwrap();
        for file in LAB_FILES {
            let path = dir.join(file.path);
            assert!(path.is_file(), "falta {}", path.display());
            assert_eq!(fs::read_to_string(&path).unwrap(), file.content);
            #[cfg(unix)]
            {
                use std::os::unix::fs::PermissionsExt;
                let mode = fs::metadata(&path).unwrap().permissions().mode();
                assert_ne!(mode & 0o111, 0, "{} no es ejecutable", path.display());
            }
        }

        install(&dir).unwrap();
        fs::remove_dir_all(&dir).unwrap();
    }
}
