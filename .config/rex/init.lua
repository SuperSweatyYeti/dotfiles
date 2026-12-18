-- Rex config for Linux. Rex Rune and the official Rex apps both read these
-- shortcuts from this server. Apply changes with: rex config reload

-- Switch tabs
rex.bind("ctrl+shift+[", "client.tab.previous")
rex.bind("ctrl+shift+]", "client.tab.next")

-- Close the focused pane, or the tab if it has only one (same as Ctrl+Shift+W).
-- This also keeps Ctrl+Q from starting visual block mode in Neovim; use Ctrl+V.
rex.bind("ctrl+q", "client.close")

-- Close the whole tab, even when it is split
rex.bind("ctrl+shift+q", "client.tab.close")

-- Ctrl+B also opens the command palette (as well as Ctrl+Shift+P)
rex.bind("ctrl+b", "client.palette.toggle")

-- Session picker (Ctrl+K is used for moving between panes)
rex.bind("ctrl+shift+k", "session.switch")

-- Let Ctrl+V reach the program (visual block mode in Neovim) instead of pasting.
-- Paste with Ctrl+Shift+V.
rex.unbind("ctrl+v")
rex.bind("ctrl+shift+v", "pane.paste")

-- Ctrl+H/J/K/L moves between panes, and works together with Neovim.
-- The key goes to the program instead when:
--   * the tab has only one pane, so Ctrl+L still clears the screen and so on
--   * Neovim/Vim is running in the pane (it calls `rex focus` at its edge split)
--   * a full-screen program is running through SSH, as that may be Neovim
local function is_vim(name)
  name = (name or ""):lower()
  return name == "nvim" or name == "vim" or name == "vi" or name == "gvim"
end

local function navigate(ctx, letter, direction)
  local sid  = ctx.session_id or rex.session_id
  local view = rex.call("session.view", { session_id = sid })
  local block, count = nil, 0
  for _, w in ipairs(view.windows or {}) do
    if w.window_id == view.active_window_id then
      block = w.focused_block_id
      for _, layer in ipairs(w.layers or {}) do count = count + #(layer.blocks or {}) end
    end
  end
  if not block then return end

  local function method(name)
    local ok, r = pcall(rex.call, "block.method",
      { session_id = sid, block_id = block, method = name })
    return ok and r or nil
  end

  local pass = count < 2
  if not pass then
    local p    = method("process")
    local name = p and p.foreground and p.foreground.name or ""
    pass = is_vim(name)
    if not pass and name:match("^ssh") then
      local m = method("modes")
      pass = m ~= nil and m.screen == "alternate"
    end
  end

  if pass then
    -- Sent straight to the program, so it doesn't trigger these shortcuts again.
    for _, action in ipairs({ "press", "release" }) do
      rex.call("block.event", {
        session_id = sid,
        block_id   = block,
        event      = { type = "key", payload = {
          key = "key_" .. letter, mods = "ctrl", consumed_mods = "", text = "",
          unshifted_codepoint = letter:byte(), action = action,
        } },
      })
    end
  else
    rex.call("session.focus_direction", { session_id = sid, direction = direction })
  end
end

for letter, direction in pairs({ h = "left", j = "down", k = "up", l = "right" }) do
  rex.action{
    name     = "navigate_" .. direction,
    title    = "Navigate " .. direction:sub(1, 1):upper() .. direction:sub(2) .. " (Panes and Neovim)",
    category = "Pane",
    run      = function(ctx, args) navigate(ctx, letter, direction) end,
  }
  rex.bind("ctrl+" .. letter, "navigate_" .. direction)
end

-- Shell profiles: each opens a new tab with its own color scheme. Rex Rune only shows the
-- background with Settings > Terminal > Colours > Keep program backgrounds turned on.
local schemes = {
  gruvbox_dark_hard = {
    fg = "#EBDBB2", bg = "#1D2021", cursor = "#EBDBB2",
    palette = {
      "#1D2021", "#CC241D", "#98971A", "#D79921", "#458588", "#B16286", "#689D6A", "#A89984",
      "#928374", "#FB4934", "#B8BB26", "#FABD2F", "#83A598", "#D3869B", "#8EC07C", "#EBDBB2",
    },
  },
}

-- The escape sequences that apply a scheme
local function colors(name)
  local c = schemes[name]
  local out = "\27]10;" .. c.fg .. "\7\27]11;" .. c.bg .. "\7\27]12;" .. c.cursor .. "\7"
  for i, color in ipairs(c.palette or {}) do
    out = out .. "\27]4;" .. (i - 1) .. ";" .. color .. "\7"
  end
  return out
end

-- The Rex server can start before the desktop, so its panes lack the variables that GUI
-- programs need. This gets the current ones from systemd, then starts zsh as usual.
-- The programs open on the server's screen, even when the Rex app is on another computer.
local local_display_zsh = [[
vars=$(systemctl --user show-environment |
  grep -E '^(DISPLAY|WAYLAND_DISPLAY|XAUTHORITY|XDG_CURRENT_DESKTOP|XDG_SESSION_TYPE)=')
[ -n "$vars" ] && export $vars
exec zsh -l
]]

-- Pane label -> startup command. The label marks a profile's panes, so splits can tell them
-- from ordinary ones. Renaming a pane makes its splits ordinary again.
local profiles = {
  ["bash gruvbox"] = { "bash", "-c", "printf %s '" .. colors("gruvbox_dark_hard") .. "'; exec bash" },
  ["zsh local display"] = { "sh", "-c", local_display_zsh },
}

local function profile_block(label, cwd)
  return { block = {
    flavor  = "com.superlogical.terminal.shell",
    label   = label,
    options = { command = profiles[label], shell = "none", cwd = cwd },
  } }
end

rex.action{
  name     = "tab_bash_gruvbox",
  title    = "New Tab: Bash (Gruvbox)",
  category = "Profiles",
  keywords = "bash gruvbox dark shell profile terminal",
  run      = function(ctx, args)
    local w, err = rex.session.new_window{ layout = profile_block("bash gruvbox") }
    if err ~= nil then error(err, 0) end
    return { window_id = w.window_id }
  end,
}
rex.bind("ctrl+alt+1", "tab_bash_gruvbox")

rex.action{
  name     = "tab_zsh_local_display",
  title    = "New Tab: Zsh (Local Display ENVs)",
  category = "Profiles",
  keywords = "zsh local display env gui wayland x11 shell profile terminal",
  run      = function(ctx, args)
    local w, err = rex.session.new_window{ layout = profile_block("zsh local display") }
    if err ~= nil then error(err, 0) end
    return { window_id = w.window_id }
  end,
}
rex.bind("ctrl+alt+2", "tab_zsh_local_display")

-- Splits keep the profile, or else the shell, of the pane they come from, and its
-- folder. Any other pane (a program started directly, SSH, sessions on other hosts) gets
-- Rex's normal split.
local split_shells = { bash = true, zsh = true, fish = true, pwsh = true, nu = true }

local function split_pane(ctx, direction)
  local child, label
  if ctx.block_id and not ctx.server then
    local p = rex.block.call("com.superlogical.terminal", "process", { block_id = ctx.block_id })
    child = p and p.child
    local d = rex.session.describe_block{ block_id = ctx.block_id }
    label = d and d.block and d.block.label
  end
  local layout
  if profiles[label or ""] then
    layout = profile_block(label, child and child.cwd)
  elseif child and child.path and split_shells[((child.name or ""):gsub("^%-", ""))] then
    layout = rex.layout.block{
      flavor  = "com.superlogical.terminal.shell",
      options = { shell = child.path, cwd = child.cwd },
    }
  end
  if not layout then
    rex.client.queue("pane.split." .. direction)
    return
  end
  local _, err = rex.session.new_split{
    anchor_id = ctx.block_id,
    direction = (direction == "left" or direction == "right") and "horizontal" or "vertical",
    side      = (direction == "left" or direction == "up") and "before" or "after",
    focus     = true,
    layout    = layout,
  }
  if err ~= nil then error(err, 0) end
end

for _, direction in ipairs({ "left", "right", "up", "down" }) do
  rex.action{
    name     = "split_" .. direction,
    -- Direction first, so typing "right" in Commands matches the start of the title
    title    = direction:sub(1, 1):upper() .. direction:sub(2) .. " Split (Same Profile)",
    keywords = direction .. " split pane " .. direction,
    category = "Pane",
    run      = function(ctx, args) split_pane(ctx, direction) end,
  }
end

-- Rex Rune's usual split keys (Ctrl+D stays free, as it ends the shell on Linux)
rex.bind("ctrl+shift+d", "split_right")
rex.bind("ctrl+alt+d", "split_down")
