exports('list', function()
  local list = {}
  for i = 0, GetNumResources() - 1 do list[#list + 1] = GetResourceByFindIndex(i) end
  return list
end)
