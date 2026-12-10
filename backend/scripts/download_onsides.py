"""Download the OnSIDES data release into backend/data/.

Run from the project root (after download_sider.py):
    python backend/scripts/download_onsides.py

OnSIDES (Tanaka et al., Med 2025; github.com/tatonetti-lab/onsides) reads drug
labels from the US, EU, UK and Japan with a language model (PubMedBERT) and
lists the adverse effects it finds as MedDRA terms. It covers drugs approved
after 2015 that SIDER does not have (e.g. semaglutide), and it uses standard
RxNorm ingredient names. Data license: CC BY 4.0.

We keep the zip as it is; build_db.py reads the CSV files straight from it.
"""

from pathlib import Path

import requests

VERSION = "v3.1.1"  # latest data release (v3.2.x releases changed only code)
ZIP_NAME = f"onsides-{VERSION}.zip"
URL = f"https://github.com/tatonetti-lab/onsides/releases/download/{VERSION}/{ZIP_NAME}"

DATA_DIR = Path(__file__).resolve().parent.parent / "data"


def main():
    DATA_DIR.mkdir(parents=True, exist_ok=True)
    target = DATA_DIR / ZIP_NAME
    if target.exists():
        print(f"already there: {ZIP_NAME}")
        return
    print(f"downloading {ZIP_NAME} (about 85 MB) ...")
    partial = target.with_suffix(".part")
    with requests.get(URL, stream=True, timeout=120) as response:
        response.raise_for_status()
        with open(partial, "wb") as f:
            for chunk in response.iter_content(chunk_size=1 << 20):
                f.write(chunk)
    partial.rename(target)  # only a complete download gets the real name
    print(f"  saved {target.stat().st_size / 1024 / 1024:.1f} MB")


if __name__ == "__main__":
    main()
