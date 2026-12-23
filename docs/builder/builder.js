// Job script builder. Plain JavaScript, no network: writes a Slurm script from a form.
(function () {
  "use strict";
  var FIELDS = [
    ["name", "Job name", "my_job"],
    ["partition", "Partition", "cpu"],
    ["account", "Account", "my_account"],
    ["time", "Time limit", "04:00:00"],
    ["cpus", "CPUs per task", "1"],
    ["mem", "Memory", "4G"],
    ["array", "Array (empty = one job)", "0-99%10"],
    ["exclude", "Nodes to avoid", ""],
    ["modules", "Modules, with spaces", ""],
    ["env", "Conda environment", ""],
    ["command", "Command", "python scripts/run.py"]
  ];
  var PRESETS = {
    "One job": { array: "", command: "python scripts/run.py" },
    "Array": { array: "0-99%10", command: 'python scripts/run.py "$SLURM_ARRAY_TASK_ID"' },
    "R script": { array: "", command: "Rscript --vanilla scripts/run.R" }
  };
  var CHECKS = {
    name: [/^[\w.-]+$/, "Job name: use letters, numbers, dots, dashes and underscores."],
    time: [/^(\d+-)?\d{1,2}(:\d{2}){0,2}$/, "Time limit: write 04:00:00, or 2-00:00:00 for two days."],
    cpus: [/^[1-9]\d*$/, "CPUs per task: write a whole number."],
    mem: [/^[1-9]\d*[KMGT]?$/, "Memory: write a number and a unit, such as 4G."],
    array: [/^\d+(-\d+(:\d+)?)?(,\d+(-\d+(:\d+)?)?)*(%[1-9]\d*)?$/, "Array: write 0-99%10, for tasks 0 to 99 with 10 at once."]
  };

  function script(v) {
    var out = ["#!/bin/bash", "#SBATCH --job-name=" + (v.name || "my_job")];
    [["partition", "partition"], ["account", "account"], ["time", "time"], ["cpus", "cpus-per-task"],
     ["mem", "mem"], ["array", "array"], ["exclude", "exclude"]].forEach(function (p) {
      if (v[p[0]]) out.push("#SBATCH --" + p[1] + "=" + v[p[0]]);
    });
    out.push("#SBATCH --output=logs/" + (v.array ? "%x_%A_%a" : "%x_%j") + ".out", "", "set -eo pipefail");
    if (v.modules) v.modules.split(/\s+/).forEach(function (m) { out.push("module load " + m); });
    if (v.env) out.push('source "$(conda info --base)/etc/profile.d/conda.sh"', "conda activate " + v.env);
    out.push("set -u", "", 'export OMP_NUM_THREADS="${SLURM_CPUS_PER_TASK:-1}"',
      'echo "start $(date) on $(hostname)' + (v.array ? ", task $SLURM_ARRAY_TASK_ID" : "") + '"', "",
      v.command || "echo 'your command here'", "", 'echo "done $(date)"', "");
    return out.join("\n");
  }

  function problems(v) {
    var list = Object.keys(CHECKS).filter(function (k) { return v[k] && !CHECKS[k][0].test(v[k]); })
      .map(function (k) { return CHECKS[k][1]; });
    if (/^[1-9]\d*$/.test(v.cpus) && Number(v.cpus) > 1)
      list.push("More than 1 CPU: does your program use them? Most scripts and crop models use one.");
    return list;
  }

  function el(tag, props, kids) {
    var e = Object.assign(document.createElement(tag), props || {});
    (kids || []).forEach(function (k) { e.append(k); });
    return e;
  }

  function start(root) {
    if (root.dataset.ready) return;
    root.dataset.ready = "1";
    root.textContent = "";
    root.append(el("style", { textContent:
      "#sbatch-builder .sb-grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(200px,1fr));gap:12px 16px;margin:12px 0}" +
      "#sbatch-builder label{display:block;font-size:.85em}#sbatch-builder .sb-wide{grid-column:1/-1}" +
      "#sbatch-builder input{display:block;width:100%;box-sizing:border-box;margin-top:4px;padding:6px 8px;font:inherit;font-family:var(--mono);color:var(--fg);background:var(--bg);border:1px solid var(--searchbar-border-color,#aaa);border-radius:4px}" +
      "#sbatch-builder button{font:inherit;font-size:.9em;padding:5px 12px;margin:0 8px 8px 0;color:var(--fg);background:var(--soft);border:1px solid var(--searchbar-border-color,#aaa);border-radius:4px;cursor:pointer}" +
      "#sbatch-builder button:hover{border-color:var(--accent)}#sbatch-builder .sb-msg{color:var(--warning);margin:0 0 12px;padding-left:1.2em}" }));
    var inputs = {}, grid = el("div", { className: "sb-grid" });
    FIELDS.forEach(function (f) {
      inputs[f[0]] = el("input", { type: "text", value: f[2], id: "sb-" + f[0], spellcheck: false, autocomplete: "off" });
      grid.append(el("label", { htmlFor: "sb-" + f[0], className: f[0] === "command" ? "sb-wide" : "" }, [f[1], inputs[f[0]]]));
    });
    var presets = el("div"), msg = el("ul", { className: "sb-msg" }), code = el("code");
    msg.setAttribute("aria-live", "polite");
    function values() {
      var v = {};
      FIELDS.forEach(function (f) { v[f[0]] = inputs[f[0]].value.trim(); });
      return v;
    }
    function draw() {
      var v = values();
      code.textContent = script(v);
      msg.replaceChildren.apply(msg, problems(v).map(function (p) { return el("li", { textContent: p }); }));
    }
    Object.keys(PRESETS).forEach(function (name) {
      presets.append(el("button", { type: "button", textContent: name, onclick: function () {
        Object.keys(PRESETS[name]).forEach(function (k) { inputs[k].value = PRESETS[name][k]; });
        draw();
      } }));
    });
    var copy = el("button", { type: "button", textContent: "Copy script", onclick: function () {
      navigator.clipboard.writeText(code.textContent).then(
        function () { copy.textContent = "Copied"; setTimeout(function () { copy.textContent = "Copy script"; }, 1500); },
        function () { getSelection().selectAllChildren(code); copy.textContent = "Selected: press Ctrl-C"; });
    } });
    var save = el("button", { type: "button", textContent: "Download", onclick: function () {
      var url = URL.createObjectURL(new Blob([code.textContent], { type: "text/plain" }));
      el("a", { href: url, download: (values().name || "my_job") + ".sbatch" }).click();
      setTimeout(function () { URL.revokeObjectURL(url); }, 1000);
    } });
    grid.addEventListener("input", draw);
    root.append(presets, grid, msg, el("pre", {}, [code]), el("div", {}, [copy, save]),
      el("p", {}, ["Create the log folder, then submit: ", el("code", { textContent: "mkdir -p logs && sbatch my_job.sbatch" })]));
    inputs.array.value = "";
    draw();
  }

  if (typeof module !== "undefined") { module.exports = { script: script, problems: problems }; return; }
  var root = document.getElementById("sbatch-builder");
  if (root) start(root);
})();
