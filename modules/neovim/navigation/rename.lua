-- Moving or renaming a file tells the attached language servers, which answer
-- with whatever else has to change, such as imports in other files. Their
-- edits land in buffers unsaved, like any other refactoring.
local M = {}

local function params(from, to)
  return { files = { { oldUri = vim.uri_from_fname(from), newUri = vim.uri_from_fname(to) } } }
end

-- Call before the file moves. Servers such as rust-analyzer are asked for
-- their edits now, while they still know the file by its old name.
function M.will(from, to)
  for _, client in ipairs(vim.lsp.get_clients()) do
    if client:supports_method("workspace/willRenameFiles") then
      local response, err = client:request_sync("workspace/willRenameFiles", params(from, to), 5000)
      if response and response.result then
        vim.lsp.util.apply_workspace_edit(response.result, client.offset_encoding)
      elseif not response then
        vim.notify(client.name .. " did not update imports: " .. tostring(err), vim.log.levels.WARN)
      end
    end
  end
end

-- Call once the file has moved. Servers such as vtsls send their edits in
-- reply to this.
function M.did(from, to)
  for _, client in ipairs(vim.lsp.get_clients()) do
    if client:supports_method("workspace/didRenameFiles") then
      client:notify("workspace/didRenameFiles", params(from, to))
    end
  end
end

return M
