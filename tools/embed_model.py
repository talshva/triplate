#!/usr/bin/env python3
"""Writes TriPlate.swiftpm/ScreenCheckModel.swift from models/TriPlateScreenCheck.mlmodel.

App packages like TriPlate.swiftpm can't build .mlmodel resources, so the model is kept in
the Swift source as base64 text. After training a new model in Create ML:

    1. Save it over models/TriPlateScreenCheck.mlmodel
    2. python3 tools/embed_model.py
    3. Build and run in Xcode
"""
import base64
from pathlib import Path

root = Path(__file__).resolve().parent.parent
model = root / "models" / "TriPlateScreenCheck.mlmodel"
target = root / "TriPlate.swiftpm" / "ScreenCheckModel.swift"

text = base64.b64encode(model.read_bytes()).decode("ascii")
lines = [text[i:i + 100] for i in range(0, len(text), 100)]
body = ",\n".join(f'        "{line}"' for line in lines)

target.write_text(f'''import Foundation

/// The screen-check model trained in Create ML (models/TriPlateScreenCheck.mlmodel in the repo),
/// kept here as text: Swift Playgrounds-style app packages can't build .mlmodel resources.
/// To update it: save the new model over models/TriPlateScreenCheck.mlmodel and run
/// `python3 tools/embed_model.py`.
enum ScreenCheckModel {{
    static let base64 = [
{body}
    ].joined()
}}
''')
print(f"Wrote {target.relative_to(root)} ({model.stat().st_size:,} bytes of model)")
