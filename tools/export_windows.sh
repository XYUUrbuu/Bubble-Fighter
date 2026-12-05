#!/usr/bin/env bash
# Reproducible Windows x86_64 release export for Token 花园 v1.0.0.
# Usage: GODOT_BIN=/path/to/godot tools/export_windows.sh
set -uo pipefail

preset_name="Windows Desktop"
godot_version="4.7.2.stable"
project_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export_path="build/windows/TokenGarden.exe"
log_path="build/windows/export_windows.log"
godot_bin="${GODOT_BIN:-godot}"
template_dir="${GODOT_TEMPLATE_DIR:-${APPDATA:-$HOME/AppData/Roaming}/Godot/export_templates/$godot_version}"

fail() {
    printf 'EXPORT: FAILED - %s\n' "$1" >&2
    exit 1
}

[[ -f "$godot_bin" ]] || fail "Godot 可执行文件不存在: $godot_bin"
[[ -f "$project_root/export_presets.cfg" ]] || fail "缺少导出预设: export_presets.cfg"
grep -q "name=\"$preset_name\"" "$project_root/export_presets.cfg" \
    || fail "export_presets.cfg 中缺少预设: $preset_name"
[[ -f "$template_dir/windows_release_x86_64.exe" ]] \
    || fail "缺少 Windows 发布模板: $template_dir/windows_release_x86_64.exe"

mkdir -p "$project_root/build/windows"
rm -f "$project_root/$export_path"

cd "$project_root" || fail "无法进入项目目录: $project_root"

# 干净导入：先生成 .godot 导入缓存，再导出，避免首次导出的资源缺失。
if ! "$godot_bin" --headless --editor --quit --path "$project_root" >"$log_path" 2>&1; then
    cat "$log_path" >&2
    fail "headless 导入失败，Godot 日志见 $log_path"
fi

if ! "$godot_bin" --headless --path "$project_root" --export-release "$preset_name" "$export_path" >>"$log_path" 2>&1; then
    cat "$log_path" >&2
    fail "导出失败，Godot 日志见 $log_path"
fi

[[ -f "$project_root/$export_path" ]] || fail "导出未生成 $export_path，日志见 $log_path"

printf 'EXPORT: SUCCESS - %s\n' "$export_path"