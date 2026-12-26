{pkgs}:
pkgs.runCommand "opencode-quota-regression" {nativeBuildInputs = [pkgs.bun];} ''
  cp -r ${../modules/agents/cliproxyapi/opencode-quota} quota
  cd quota
  HOME=$TMPDIR bun test ./quota.test.js
  touch "$out"
''
