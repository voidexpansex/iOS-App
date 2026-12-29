"""Extract named offline test screenshots only, never logs or automatic UI attachments."""
from pathlib import Path
import json, re, sys

def extract(folder, output):
    names = {"home", "sun", "rain", "night", "large", "offline", "detail", "missing", "radar", "selected", "question"}
    manifest = json.loads((folder/"manifest.json").read_text())
    for test in manifest:
        for item in test.get("attachments", []):
            name = item.get("suggestedHumanReadableName", "")
            label = re.split(r"[^a-z]", name.removeprefix("MistReview-"), maxsplit=1)[0]
            if not name.startswith("MistReview-") or label not in names:
                continue
            image = folder/Path(item["exportedFileName"]).name
            data = image.read_bytes()
            if data.startswith(b"\x89PNG\r\n\x1a\n"):
                output.mkdir(exist_ok=True, parents=True)
                (output/(label+".png")).write_bytes(data)
                print("Saved", label)

if __name__=="__main__":
    extract(Path(sys.argv[1]), Path(sys.argv[2]))
