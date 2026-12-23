-- Open the markdown preview in the browser of the *other* Mac: from zm-mini it
-- opens on zm-air, from zm-air on zm-mini. Bound to <leader>xp in
-- lua/plugins/markdown-preview.lua.
--
-- The preview server only listens on this machine's 127.0.0.1, so one ssh
-- connection does two jobs: it reverse-forwards the server's port, making the
-- same localhost URL work over there, and it runs a loop that `open`s each URL
-- written to its stdin. The connection lives as long as the preview does.
local M = {}

local PEERS = { ["zm-mini"] = "zm-air", ["zm-air"] = "zm-mini" }

local tunnel -- { job = channel id, port = string, peer = string, bufs = { [bufnr] = true } }

local function notify(msg, level)
  vim.notify(msg, level or vim.log.levels.INFO, { title = "Markdown Preview" })
end

local function find_peer()
  -- LocalHostName, not hostname(): the latter can change with the network.
  local host = vim.trim(vim.fn.system({ "scutil", "--get", "LocalHostName" }))
  return PEERS[host], host
end

local function close_tunnel()
  local t = tunnel
  tunnel = nil
  if t then
    t.closing = true
    -- Give the server's "close page" message time to cross before hanging up.
    vim.defer_fn(function()
      vim.fn.jobstop(t.job)
    end, 1000)
  end
end

local function open_tunnel(peer, port)
  local t = { port = port, peer = peer, bufs = {} }
  local stderr = {}
  t.job = vim.fn.jobstart({
    "ssh",
    "-T",
    "-o",
    "BatchMode=yes",
    "-o",
    "ConnectTimeout=5",
    "-o",
    "ExitOnForwardFailure=yes",
    "-R",
    port .. ":127.0.0.1:" .. port,
    peer,
    'while IFS= read -r url; do open "$url" || exit; done',
  }, {
    on_stderr = function(_, data)
      vim.list_extend(stderr, data)
    end,
    on_exit = function(_, code)
      if tunnel == t then
        tunnel = nil
      end
      if not t.closing then
        local why = vim.trim(table.concat(stderr, "\n"))
        notify(("Lost %s (ssh exit %d)\n%s"):format(peer, code, why), vim.log.levels.ERROR)
      end
    end,
  })
  return t
end

-- Hang up if the preview server is gone, e.g. <leader>mp just stopped it.
function M.prune()
  if tunnel and vim.fn["mkdp#rpc#get_server_status"]() ~= 1 then
    close_tunnel()
  end
end

-- Called by the preview server, via g:mkdp_browserfunc, with the page's URL.
function M.open(url)
  vim.g.mkdp_browserfunc = "" -- one-shot: <leader>mp keeps opening locally
  local port, buf = url:match(":(%d+)/page/(%d+)")
  local peer = find_peer()
  if not (port and peer) then
    return
  end
  if tunnel and tunnel.port ~= port then
    close_tunnel()
  end
  tunnel = tunnel or open_tunnel(peer, port)
  tunnel.bufs[tonumber(buf)] = true
  vim.fn.chansend(tunnel.job, url .. "\n")
  notify("Opening on " .. peer)
end

function M.toggle()
  if vim.bo.filetype ~= "markdown" then
    return notify("Not a markdown buffer", vim.log.levels.WARN)
  end
  local peer, host = find_peer()
  if not peer then
    return notify("No peer configured for " .. host, vim.log.levels.WARN)
  end

  M.prune()
  if tunnel and tunnel.bufs[vim.api.nvim_get_current_buf()] then
    vim.fn["mkdp#util#stop_preview"]()
    close_tunnel()
    return
  end

  vim.cmd([[
    function! MkdpOpenOnPeer(url) abort
      call v:lua.require'config.peer_preview'.open(a:url)
    endfunction
  ]])
  vim.g.mkdp_browserfunc = "MkdpOpenOnPeer"
  vim.fn["mkdp#util#open_preview_page"]()
end

return M
