#!/usr/bin/env python3
"""Run/export the save-free Sishui prototype and serve it only on loopback."""
import argparse
import errno
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import os
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import webbrowser
from urllib.request import urlopen
from urllib.error import URLError

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "builds/sishui-source"
WEB = ROOT / "builds/sishui-prototype"
LOGS = ROOT / "builds/logs/sishui-prototype"
SCENE = "scenes/prototypes/sishui_prototype.tscn"
NOTICES = ["assets/ui/FONT-LICENSE-KAI.txt", "assets/ui/FANDOL-README.txt", "assets/ui/FONT-LICENSE-READING.txt"]


def resources():
    pending = [SCENE]
    visited = set()
    while pending:
        relative = pending.pop()
        if relative in visited:
            continue
        path = ROOT / "godot" / relative
        if not path.is_file() or not path.resolve().is_relative_to(ROOT / "godot"):
            raise SystemExit(f"原型资源无效：{relative}")
        visited.add(relative)
        if path.suffix in {".gd", ".tscn", ".tres", ".gdshader"}:
            pending.extend(re.findall(r'res://([^"\s)]+)', path.read_text()))
    return sorted(visited)


def isolated_editor(godot):
    # macOS requires the complete signed app bundle. A self-contained marker
    # beside this copy directs editor preferences into ignored builds.
    runtime = ROOT / "builds/sishui-runtime"
    runtime.mkdir(parents=True, exist_ok=True)
    installed = Path(godot).resolve()
    app = installed.parent.parent.parent
    if app.suffix != ".app":
        raise SystemExit("此本机启动器需要Godot.app中的执行文件。")
    destination = runtime / "Godot.app"
    binary = destination / "Contents/MacOS/Godot"
    if not binary.exists():
        shutil.copytree(app, destination, dirs_exist_ok=True)
    version = subprocess.check_output([str(binary), "--version"], text=True).strip()
    if not version.startswith("4.7.2."):
        raise SystemExit(f"需要Godot 4.7.2，当前为{version}")
    (runtime / "_sc_").touch()
    return str(binary)


def checked_run(godot, project, arguments, name):
    LOGS.mkdir(parents=True, exist_ok=True)
    result = subprocess.run(
        [godot, "--headless", "--path", str(project), "--log-file",
         str(LOGS / f"{name}.engine.log"), *arguments],
        cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    log = LOGS / f"{name}.log"
    log.write_text(result.stdout)
    issues = [line for line in result.stdout.splitlines()
              if any(term in line for term in ("ERROR:", "WARNING:", "SCRIPT ERROR:"))]
    for issue in issues:
        print(issue, flush=True)
    if result.returncode or any("ERROR:" in issue for issue in issues):
        raise SystemExit(f"Godot检查未通过，完整日志：{log}")
    print(f"完成：{log}", flush=True)


def prepare():
    SOURCE.mkdir(parents=True, exist_ok=True)
    selected = sorted(resources() + NOTICES)
    for relative in selected:
        origin = ROOT / "godot" / relative
        target = SOURCE / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        for suffix in ["", ".import", ".uid"]:
            src = Path(str(origin) + suffix)
            dst = Path(str(target) + suffix)
            if dst.is_symlink():
                raise SystemExit(f"暂存目标不能为符号链接：{dst}")
            if src.is_file():
                shutil.copyfile(src, dst)
    (SOURCE / "project.godot").write_text(f'''config_version=5

[application]
config/name="关公 · 汜水关玩法原型"
run/main_scene="res://{SCENE}"
config/features=PackedStringArray("4.7", "GL Compatibility")

[display]
window/size/viewport_width=960
window/size/viewport_height=540
window/size/window_width_override=1280
window/size/window_height_override=720
window/stretch/mode="canvas_items"

[rendering]
renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
environment/defaults/default_clear_color=Color(0.05, 0.075, 0.06, 1)
''')
    templates = Path.home() / "Library/Application Support/Godot/export_templates/4.7.2.stable"
    (SOURCE / "export_presets.cfg").write_text(f'''[preset.0]
name="Web"
platform="Web"
runnable=true
export_filter="resources"
export_files=PackedStringArray({", ".join(json.dumps("res://" + item) for item in resources())})
include_filter="assets/ui/*.txt"
exclude_filter="scripts/*_test.gd,scripts/*_fixture.gd"
export_path="../sishui-prototype/index.html"
script_export_mode=2

[preset.0.options]
custom_template/debug="{templates / 'web_nothreads_debug.zip'}"
custom_template/release="{templates / 'web_nothreads_release.zip'}"
variant/thread_support=false
vram_texture_compression/for_desktop=true
html/export_icon=false
html/canvas_resize_policy=2
html/focus_canvas_on_start=true
progressive_web_app/enabled=false
''')
    print(f"独立来源：{len(selected)}个资源；不包含正式游戏入口或存档脚本。", flush=True)


class Handler(SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header("Cache-Control", "no-store")
        super().end_headers()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default=os.environ.get("GODOT", "/Applications/Godot.app/Contents/MacOS/Godot"))
    parser.add_argument("--export", action="store_true")
    parser.add_argument("--serve", action="store_true")
    parser.add_argument("--open", action="store_true", help="Open the local prototype in the default browser")
    parser.add_argument("--port", type=int, default=8974)
    args = parser.parse_args()
    if args.export or not args.serve:
        installed = shutil.which(args.godot)
        if not installed:
            raise SystemExit("请使用--godot指定Godot 4.7.2。")
        godot = isolated_editor(installed)
        prepare()
        LOGS.mkdir(parents=True, exist_ok=True)
        checked_run(godot, SOURCE, ["--editor", "--import", "--quit"], "isolated-import")
        if args.export:
            WEB.mkdir(parents=True, exist_ok=True)
            checked_run(godot, SOURCE, ["--export-release", "Web", str(WEB / "index.html")], "export")
            fingerprint = {}
            for relative in sorted(resources() + NOTICES):
                for suffix in ["", ".import", ".uid"]:
                    path = ROOT / "godot" / (relative + suffix)
                    if path.is_file():
                        fingerprint[relative + suffix] = hashlib.sha256(path.read_bytes()).hexdigest()
            (WEB / "build-info.json").write_text(json.dumps({"format": 1, "source_files": fingerprint}, ensure_ascii=False, indent=2) + "\n")
            print(f"本机网页：{WEB / 'index.html'}", flush=True)
        else:
            raise SystemExit(subprocess.call([godot, "--path", str(SOURCE), "--log-file", str(LOGS / "native.log")], cwd=ROOT))
    if args.serve:
        if not (WEB / "index.html").is_file():
            raise SystemExit("请先运行python3 tools/sishui_prototype.py --export。")
        url = f"http://127.0.0.1:{args.port}/"
        try:
            server = ThreadingHTTPServer(("127.0.0.1", args.port), partial(Handler, directory=str(WEB)))
        except OSError as error:
            if error.errno != errno.EADDRINUSE:
                raise
            try:
                with urlopen(url + "build-info.json", timeout=2) as response:
                    same_demo = response.read() == (WEB / "build-info.json").read_bytes()
            except (OSError, URLError):
                same_demo = False
            if not same_demo:
                raise SystemExit(f"端口{args.port}已有其他服务，请用--port指定另一端口。")
            print(f"汜水关试玩服务已运行：{url}，刷新页面载入最新版本。", flush=True)
            if args.open:
                webbrowser.open(url)
            return
        url = f"http://127.0.0.1:{server.server_port}/"
        print(f"汜水关试玩：{url} （Ctrl+C停止）", flush=True)
        if args.open:
            webbrowser.open(url)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass
        finally:
            server.server_close()


if __name__ == "__main__":
    main()
