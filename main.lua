ESX = exports['es_extended']:getSharedObject()

local esxStaffGroups = {
    mod = true,
    supmod = true,
    admin = true,
    superadmin = true,
    staff = true,
    gamemaster = true,
    _dev = true,
}

local function emitCharacterLog(action, payload)
    local details = type(payload) == 'table' and payload or {}
    details.action = action
    pcall(function()
        exports['es_extended']:EmitLoopServerLog('CHARACTER', details)
    end)
end

local function NormalizeAccount(accountId)
    local account = tostring(accountId or 'money')
    if account == 'cash' then
        account = 'money'
    end
    return account
end

local function GetFunds(source, accountId)
    local account = NormalizeAccount(accountId)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then
        return 0
    end

    if account == 'bank' and xPlayer.getAccount then
        local accountData = xPlayer.getAccount('bank')
        return (accountData and tonumber(accountData.money)) or 0
    end

    if account == 'money' and xPlayer.getMoney then
        return tonumber(xPlayer.getMoney()) or 0
    end

    if xPlayer.getAccount then
        local accountData = xPlayer.getAccount(account)
        return (accountData and tonumber(accountData.money)) or 0
    end

    return 0
end

local function RemoveFunds(source, accountId, amount)
    local account = NormalizeAccount(accountId)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then
        return false
    end

    amount = math.floor(tonumber(amount) or 0)
    if amount <= 0 then
        return true
    end

    if account == 'bank' and xPlayer.removeAccountMoney then
        xPlayer.removeAccountMoney('bank', amount)
        return true
    end

    if account == 'money' and xPlayer.removeMoney then
        xPlayer.removeMoney(amount)
        return true
    end

    if xPlayer.removeAccountMoney then
        xPlayer.removeAccountMoney(account, amount)
        return true
    end

    return false
end

local function AddFunds(source, accountId, amount)
    local account = NormalizeAccount(accountId)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then
        return false
    end

    amount = math.floor(tonumber(amount) or 0)
    if amount <= 0 then
        return true
    end

    if account == 'bank' and xPlayer.addAccountMoney then
        xPlayer.addAccountMoney('bank', amount)
        return true
    end

    if account == 'money' and xPlayer.addMoney then
        xPlayer.addMoney(amount)
        return true
    end

    if xPlayer.addAccountMoney then
        xPlayer.addAccountMoney(account, amount)
        return true
    end

    return false
end

local function IsAdminPlayer(xPlayer)
    if not xPlayer then
        return false
    end

    return exports['es_extended']:HasPermission(xPlayer.source, 'CharacterCreator', 'bypass')
end

local function HasLpCoreStaffAction(source, sectionKey, actionKey, fallback)
    if source == 0 then
        return true
    end

    local ok, allowed = pcall(function()
        return exports['es_extended']:HasPermission(source, sectionKey, actionKey)
    end)

    if ok then
        return allowed == true
    end

    return fallback == true
end

local function ResolveIdentifier(source)
    local xPlayer = ESX.GetPlayerFromId(source)
    if xPlayer and xPlayer.identifier then
        return xPlayer.identifier, xPlayer
    end

    local pendingIdentifier = exports['esx_multicharacter'] and exports['esx_multicharacter']:GetPendingIdentifier(source)
    if pendingIdentifier then
        return pendingIdentifier, xPlayer
    end

    return nil, xPlayer
end

local function NormalizeSex(value)
    local sex = tostring(value or 'm'):lower()
    if sex == 'female' or sex == 'femme' or sex == 'f' then
        return 'f'
    end
    return 'm'
end

local lpCorePropPreviewCategoryMap = {
    [0] = 'hat',
    [1] = 'glasses',
    [2] = 'ears',
    [6] = 'watches',
    [7] = 'bracelets',
}

local lpCoreClothingPreviewCategoryMap = {
    [1] = 'mask',
    [3] = 'arms',
    [4] = 'pants',
    [5] = 'bags',
    [6] = 'shoes',
    [7] = 'chain',
    [8] = 'tshirt',
    [9] = 'bproof',
    [10] = 'sticker',
    [11] = 'torso',
}

local function ParseLpCorePreviewTarget(category, fileName)
    if tostring(category or ''):lower() ~= 'clothing' then
        return nil
    end

    local normalized = tostring(fileName or '')
    local gender, propIdText, drawableText, textureText = normalized:match('^(male|female)_prop_(%d+)_(%d+)_(%d+)$')
    if not gender then
        gender, propIdText, drawableText = normalized:match('^(male|female)_prop_(%d+)_(%d+)$')
    end

    if gender then
        local propId = tonumber(propIdText)
        local drawable = tonumber(drawableText)
        local texture = tonumber(textureText) or 0

        return {
            gender = gender,
            category = lpCorePropPreviewCategoryMap[propId],
            drawable = drawable,
            texture = texture,
        }
    end

    local componentIdText
    gender, componentIdText, drawableText, textureText = normalized:match('^(male|female)_(%d+)_(%d+)_(%d+)$')
    if not gender then
        gender, componentIdText, drawableText = normalized:match('^(male|female)_(%d+)_(%d+)$')
    end

    if not gender then
        return nil
    end

    local componentId = tonumber(componentIdText)
    local drawable = tonumber(drawableText)
    local texture = tonumber(textureText) or 0

    return {
        gender = gender,
        category = lpCoreClothingPreviewCategoryMap[componentId],
        drawable = drawable,
        texture = texture,
    }
end

local function BuildPreviewImageManifestFromUploads()
    local resourceState = GetResourceState('lpCore')
    if resourceState == 'missing' or resourceState == 'unknown' then
        return {}
    end

    local rawManifest = LoadResourceFile('lpCore', 'images/uploads.json')
    if not rawManifest or rawManifest == '' then
        return {}
    end

    local ok, decoded = pcall(json.decode, rawManifest)
    if not ok or type(decoded) ~= 'table' then
        return {}
    end

    local manifest = {}

    for categoryName, entries in pairs(decoded) do
        if type(entries) == 'table' then
            for fileName, entry in pairs(entries) do
                if type(entry) == 'table' then
                    local preview = entry.preview
                    if type(preview) ~= 'table' then
                        preview = ParseLpCorePreviewTarget(categoryName, fileName)
                    end

                    local gender = tostring(preview and preview.gender or ''):lower()
                    local previewCategory = tostring((preview and (preview.category or preview.previewCategory)) or ''):lower()
                    local drawable = math.floor(tonumber(preview and preview.drawable) or -1)

                    if (gender == 'male' or gender == 'female') and previewCategory ~= '' and drawable >= 0 then
                        manifest[gender] = manifest[gender] or {}
                        manifest[gender][previewCategory] = manifest[gender][previewCategory] or {}
                        manifest[gender][previewCategory][tostring(drawable)] = {
                            url = type(entry.url) == 'string' and entry.url ~= '' and entry.url or nil,
                            version = tostring(entry.version or entry.updatedAt or entry.uploadedAt or os.time()),
                            provider = entry.provider,
                            uploadedAt = entry.uploadedAt,
                        }
                    end
                end
            end
        end
    end

    return manifest
end

local schemaInitStarted = false

local function EnsureSavedClothesTable()
    MySQL.query([[
        CREATE TABLE IF NOT EXISTS lpcharacter_saved_clothes (
            id INT NOT NULL AUTO_INCREMENT,
            identifier VARCHAR(80) NOT NULL,
            sex VARCHAR(1) NOT NULL DEFAULT 'm',
            name VARCHAR(64) NOT NULL,
            top_drawable INT NOT NULL DEFAULT 0,
            top_texture INT NOT NULL DEFAULT 0,
            pants_drawable INT NOT NULL DEFAULT 0,
            pants_texture INT NOT NULL DEFAULT 0,
            shoes_drawable INT NOT NULL DEFAULT 0,
            shoes_texture INT NOT NULL DEFAULT 0,
            outfit_data LONGTEXT NULL,
            price INT NOT NULL DEFAULT 0,
            created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            PRIMARY KEY (id),
            INDEX idx_identifier_sex (identifier, sex)
        )
    ]])

    -- Backward-compatible migrations for existing servers.
    MySQL.query('SHOW COLUMNS FROM lpcharacter_saved_clothes LIKE ?', { 'top_texture' }, function(rows)
        if not rows or not rows[1] then
            MySQL.query('ALTER TABLE lpcharacter_saved_clothes ADD COLUMN top_texture INT NOT NULL DEFAULT 0 AFTER top_drawable')
        end
    end)

    MySQL.query('SHOW COLUMNS FROM lpcharacter_saved_clothes LIKE ?', { 'pants_texture' }, function(rows)
        if not rows or not rows[1] then
            MySQL.query('ALTER TABLE lpcharacter_saved_clothes ADD COLUMN pants_texture INT NOT NULL DEFAULT 0 AFTER pants_drawable')
        end
    end)

    MySQL.query('SHOW COLUMNS FROM lpcharacter_saved_clothes LIKE ?', { 'shoes_texture' }, function(rows)
        if not rows or not rows[1] then
            MySQL.query('ALTER TABLE lpcharacter_saved_clothes ADD COLUMN shoes_texture INT NOT NULL DEFAULT 0 AFTER shoes_drawable')
        end
    end)

    MySQL.query('SHOW COLUMNS FROM lpcharacter_saved_clothes LIKE ?', { 'outfit_data' }, function(rows)
        if not rows or not rows[1] then
            MySQL.query('ALTER TABLE lpcharacter_saved_clothes ADD COLUMN outfit_data LONGTEXT NULL AFTER shoes_texture')
        end
    end)
end

local function EnsureItemPricesTable()
    MySQL.query([[ 
        CREATE TABLE IF NOT EXISTS lpcharacter_item_prices (
            id INT NOT NULL AUTO_INCREMENT,
            sex VARCHAR(1) NOT NULL DEFAULT 'm',
            category VARCHAR(32) NOT NULL,
            drawable INT NOT NULL DEFAULT 0,
            texture INT NOT NULL DEFAULT 0,
            price INT NOT NULL DEFAULT 0,
            updated_by VARCHAR(80) NULL,
            updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
            PRIMARY KEY (id),
            UNIQUE KEY uniq_item_price (sex, category, drawable, texture)
        )
    ]])

    MySQL.query('SHOW COLUMNS FROM lpcharacter_item_prices LIKE ?', { 'texture' }, function(rows)
        if not rows or not rows[1] then
            MySQL.query('ALTER TABLE lpcharacter_item_prices ADD COLUMN texture INT NOT NULL DEFAULT 0 AFTER drawable')
        end
    end)

    MySQL.query('SHOW COLUMNS FROM lpcharacter_item_prices LIKE ?', { 'updated_by' }, function(rows)
        if not rows or not rows[1] then
            MySQL.query('ALTER TABLE lpcharacter_item_prices ADD COLUMN updated_by VARCHAR(80) NULL AFTER price')
        end
    end)

    MySQL.query('SHOW COLUMNS FROM lpcharacter_item_prices LIKE ?', { 'updated_at' }, function(rows)
        if not rows or not rows[1] then
            MySQL.query('ALTER TABLE lpcharacter_item_prices ADD COLUMN updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP AFTER updated_by')
        end
    end)
end

local function EnsureSchema()
    if schemaInitStarted then
        return
    end

    schemaInitStarted = true
    EnsureSavedClothesTable()
    EnsureItemPricesTable()
end

CreateThread(function()
    Wait(250)
    EnsureSchema()
end)

AddEventHandler('onResourceStart', function(resourceName)
    if resourceName ~= GetCurrentResourceName() then
        return
    end
    EnsureSchema()
end)

local allowedShopCategories = {
    torso = true,
    tshirt = true,
    arms = true,
    pants = true,
    shoes = true,
    sticker = true,
    accessory = true,
    mask = true,
    hat = true,
    glasses = true,
    ears = true,
    watches = true,
    bracelets = true,
    bags = true,
    bproof = true,
    chain = true,
}

local categoryPriceIndex = {
    torso = 1,
    tshirt = 2,
    arms = 3,
    pants = 4,
    shoes = 5,
    sticker = 6,
    accessory = 7,
    mask = 8,
    hat = 9,
    glasses = 10,
    ears = 11,
    watches = 12,
    bracelets = 13,
    bags = 14,
    bproof = 15,
    chain = 16,
}

local function NormalizeShopCategory(value)
    local category = tostring(value or ''):lower()
    if allowedShopCategories[category] then
        return category
    end
    return nil
end

local function ComputeUniqueItemPrice(sex, category, drawable, texture)
    local sexOffset = NormalizeSex(sex) == 'f' and 17 or 0
    local categoryIndex = categoryPriceIndex[category] or 0
    local drawableValue = math.max(0, math.floor(tonumber(drawable) or 0))
    local textureValue = math.max(0, math.floor(tonumber(texture) or 0))

    return 150 + (categoryIndex * 1000) + (drawableValue * 7) + textureValue + sexOffset
end

local function DecodeSavedOutfitData(rawValue)
    if type(rawValue) == 'table' then
        return rawValue
    end

    if type(rawValue) ~= 'string' or rawValue == '' then
        return nil
    end

    local ok, decoded = pcall(json.decode, rawValue)
    if ok and type(decoded) == 'table' then
        return decoded
    end

    return nil
end

local function MapSavedClotheRow(row)
    local outfitData = DecodeSavedOutfitData(row.outfit_data)

    return {
        clotheId = tonumber(row.id) or 0,
        name = tostring(row.name or 'Tenue'),
        top = tonumber(row.top_drawable) or 0,
        topTexture = tonumber(row.top_texture) or 0,
        pants = tonumber(row.pants_drawable) or 0,
        pantsTexture = tonumber(row.pants_texture) or 0,
        shoes = tonumber(row.shoes_drawable) or 0,
        shoesTexture = tonumber(row.shoes_texture) or 0,
        outfitData = outfitData,
        price = tonumber(row.price) or 0,
        sex = NormalizeSex(row.sex)
    }
end

local function TryTakeMoneyOrBank(source, amount)
    local price = math.floor(tonumber(amount) or 0)
    if price <= 0 then
        return true, 'money'
    end

    local cash = GetFunds(source, 'money')
    if cash >= price then
        return RemoveFunds(source, 'money', price), 'money'
    end

    local bank = GetFunds(source, 'bank')
    if bank >= price then
        return RemoveFunds(source, 'bank', price), 'bank'
    end

    return false, nil
end

local inventoryCategoryAliases = {
    torso = { 'torso', 'torsos' },
    tshirt = { 'tshirt' },
    arms = { 'torsos', 'torso' },
    pants = { 'pants' },
    shoes = { 'shoes' },
    accessory = { 'chain' },
    mask = { 'mask' },
    hat = { 'hat' },
    glasses = { 'glasses' },
    ears = { 'earrings' },
    watches = { 'watch' },
    bracelets = { 'bracelet', 'bracelets' },
    bags = { 'bag' },
    bproof = { 'bulletproof' },
    chain = { 'chain' },
}

local oxInventoryItemNames = nil

local function RefreshOxInventoryItemNames()
    oxInventoryItemNames = nil

    if GetResourceState('ox_inventory') ~= 'started' or not exports.ox_inventory or not exports.ox_inventory.Items then
        return nil
    end

    local ok, items = pcall(function()
        return exports.ox_inventory:Items()
    end)

    if not ok then
        ok, items = pcall(function()
            return exports.ox_inventory.Items()
        end)
    end

    if not ok or type(items) ~= 'table' then
        return nil
    end

    oxInventoryItemNames = {}
    for itemName, _ in pairs(items) do
        if type(itemName) == 'string' and itemName ~= '' then
            oxInventoryItemNames[string.lower(itemName)] = true
        end
    end

    return oxInventoryItemNames
end

local function GetOxInventoryItemNames()
    if oxInventoryItemNames then
        return oxInventoryItemNames
    end

    return RefreshOxInventoryItemNames()
end

local function ResolveOutfitInventoryItemName()
    local availableItems = GetOxInventoryItemNames()
    local preferred = { 'tenue', 'outfit' }

    if type(availableItems) == 'table' then
        for _, itemName in ipairs(preferred) do
            if availableItems[string.lower(itemName)] then
                return itemName
            end
        end

        for itemName in pairs(availableItems) do
            if type(itemName) == 'string' and (string.find(itemName, 'tenue', 1, true) or string.find(itemName, 'outfit', 1, true)) then
                return itemName
            end
        end
    end

    return preferred[1]
end

local function BuildSavedOutfitInventoryItem(row)
    local mapped = MapSavedClotheRow(row)
    if not mapped or not mapped.clotheId then
        return nil
    end

    local top = math.max(0, math.floor(tonumber(mapped.top) or 0))
    local topTexture = math.max(0, math.floor(tonumber(mapped.topTexture) or 0))
    local pants = math.max(0, math.floor(tonumber(mapped.pants) or 0))
    local pantsTexture = math.max(0, math.floor(tonumber(mapped.pantsTexture) or 0))
    local shoes = math.max(0, math.floor(tonumber(mapped.shoes) or 0))
    local shoesTexture = math.max(0, math.floor(tonumber(mapped.shoesTexture) or 0))
    local sexLabel = mapped.sex == 'f' and 'female' or 'male'

    local outfitData = type(mapped.outfitData) == 'table' and mapped.outfitData or {
        torso2 = { item = top, texture = topTexture },
        pants = { item = pants, texture = pantsTexture },
        shoes = { item = shoes, texture = shoesTexture },
        components = {
            { component_id = 11, drawable = top, texture = topTexture },
            { component_id = 4, drawable = pants, texture = pantsTexture },
            { component_id = 6, drawable = shoes, texture = shoesTexture },
        },
        props = {},
    }

    return {
        itemName = ResolveOutfitInventoryItemName(),
        metadata = {
            label = mapped.name,
            clotheId = mapped.clotheId,
            sex = sexLabel,
            category = 'outfit',
            savedOutfit = {
                clotheId = mapped.clotheId,
                name = mapped.name,
                top = top,
                topTexture = topTexture,
                pants = pants,
                pantsTexture = pantsTexture,
                shoes = shoes,
                shoesTexture = shoesTexture,
                outfitData = outfitData,
                price = mapped.price,
                sex = mapped.sex,
            },
            outfitData = outfitData,
            outfit = outfitData,
        }
    }
end

local function ResolveInventoryItemName(category)
    local aliases = inventoryCategoryAliases[category]
    if type(aliases) ~= 'table' or #aliases <= 0 then
        return nil
    end

    local availableItems = GetOxInventoryItemNames()
    if type(availableItems) == 'table' then
        for _, alias in ipairs(aliases) do
            local key = string.lower(tostring(alias or ''))
            if key ~= '' and availableItems[key] then
                return alias
            end
        end
    end

    return aliases[1]
end

local function BuildInventoryItemData(sex, category, drawable, texture)
    local normalizedCategory = NormalizeShopCategory(category)
    if not normalizedCategory then
        return nil
    end

    local slotCategory = ResolveInventoryItemName(normalizedCategory)
    if not slotCategory then
        return nil
    end

    local sexLabel = NormalizeSex(sex) == 'f' and 'female' or 'male'
    local drawableId = math.floor(tonumber(drawable) or -1)
    local textureId = math.floor(tonumber(texture) or 0)
    if drawableId < 0 then
        return nil
    end

    return {
        itemName = slotCategory,
        metadata = {
            sex = sexLabel,
            category = normalizedCategory,
            drawable = drawableId,
            texture = textureId,
        }
    }
end

local function GiveShopItem(source, itemName, metadata)
    if not itemName or itemName == '' then
        return false
    end

    if GetResourceState('ox_inventory') ~= 'started' or not exports.ox_inventory or not exports.ox_inventory.AddItem then
        return false
    end

    local ok, added = pcall(function()
        return exports.ox_inventory:AddItem(source, itemName, 1, metadata)
    end)

    if not ok then
        ok, added = pcall(function()
            return exports.ox_inventory.AddItem(source, itemName, 1, metadata)
        end)
    end

    if not ok then
        return false
    end

    return added ~= false and added ~= nil
end
local function GiveClothingItem(source, data)
    if not data then return false end

    local category = clothingCategoryMap[data.category] or accessoryCategoryMap[data.category]

    if not category then
        return false
    end

    return exports.ox_inventory:AddItem(source, 'clothing', 1, {
        label = data.label or data.category,
        kind = category.kind,
        id = category.id,
        drawable = data.drawable,
        texture = data.texture
    })
end
local function RemoveShopItem(source, itemName, metadata)
    if not itemName or itemName == '' then
        return false
    end

    if GetResourceState('ox_inventory') ~= 'started' or not exports.ox_inventory or not exports.ox_inventory.RemoveItem then
        return false
    end

    local ok, removed = pcall(function()
        return exports.ox_inventory:RemoveItem(source, itemName, 1, metadata)
    end)

    if not ok then
        ok, removed = pcall(function()
            return exports.ox_inventory.RemoveItem(source, itemName, 1, metadata)
        end)
    end

    if not ok then
        return false
    end

    return removed ~= false and removed ~= nil
end

local function CanCarryShopItem(source, itemName, metadata)
    if not itemName or itemName == '' then
        return false
    end

    if GetResourceState('ox_inventory') ~= 'started' or not exports.ox_inventory then
        return false
    end

    if not exports.ox_inventory.CanCarryItem then
        return true
    end

    local ok, canCarry = pcall(function()
        return exports.ox_inventory:CanCarryItem(source, itemName, 1, metadata)
    end)

    if not ok then
        ok, canCarry = pcall(function()
            return exports.ox_inventory.CanCarryItem(source, itemName, 1, metadata)
        end)
    end

    if not ok then
        return true
    end

    return canCarry ~= false
end

local function ExtractPurchasedItems(paymentType, payload)
    local extracted = {}

    local function pushItem(category, clothing)
        clothing = type(clothing) == 'table' and clothing or {}
        extracted[#extracted + 1] = {
            category = category,
            drawable = math.floor(tonumber(clothing.drawable or clothing.id) or -1),
            texture = math.floor(tonumber(clothing.texture or clothing.tex) or 0),
        }
    end

    if paymentType == 'outfit' then
        local outfitData = type(payload.outfitData) == 'table' and payload.outfitData or {}
        local components = type(outfitData.components) == 'table' and outfitData.components or {}
        for _, component in ipairs(components) do
            pushItem(component and component.category, component and component.clothing)
        end
    elseif paymentType == 'multiple' then
        local itemsData = type(payload.itemsData) == 'table' and payload.itemsData or {}
        for _, item in ipairs(itemsData) do
            pushItem(item and item.category, (item and item.clothing) or item)
        end
    elseif paymentType == 'unique' then
        local itemData = type(payload.itemData) == 'table' and payload.itemData or {}
        local uniqueCategory = itemData.category or itemData.component or itemData.slot or payload.category

        local rawClothing = itemData.clothing
        if type(rawClothing) ~= 'table' then
            rawClothing = itemData.item
        end
        if type(rawClothing) ~= 'table' then
            rawClothing = itemData
        end
        if type(rawClothing) ~= 'table' then
            rawClothing = {}
        end

        local uniqueDrawable = rawClothing.drawable or rawClothing.id or rawClothing.index or rawClothing.componentId or rawClothing.itemId
        local uniqueTexture = rawClothing.texture or rawClothing.tex or rawClothing.variation or rawClothing.textureId or 0

        extracted[#extracted + 1] = {
            category = uniqueCategory,
            drawable = math.floor(tonumber(uniqueDrawable) or -1),
            texture = math.floor(tonumber(uniqueTexture) or 0),
        }
    elseif paymentType == 'accessory' then
        extracted[#extracted + 1] = {
            category = payload.category,
            drawable = math.floor(tonumber(payload.drawable) or -1),
            texture = math.floor(tonumber(payload.texture) or 0),
        }
    end

    return extracted
end

local creatorCompleted = {}
local pendingIdentitySave = {}

local SHOP_DEBUG = true

local function EncodeDebugPayload(payload)
    local ok, encoded = pcall(json.encode, payload)
    if ok and encoded then
        return encoded
    end

    return tostring(payload)
end

local function DebugShopServer(step, payload)
    if not SHOP_DEBUG then
        return
    end
end

local function PushShopFlowDebug(source, stage, data)
    local payload = {
        stage = stage,
        data = data,
        resource = GetCurrentResourceName()
    }

    DebugShopServer('flow', payload)
    TriggerClientEvent('BlankaaCreator:debugShopFlow', source, payload)
end

AddEventHandler('onResourceStart', function(resourceName)
    if resourceName ~= GetCurrentResourceName() then
        return
    end

    DebugShopServer('resource_started', {
        resource = resourceName
    })

    EnsureSavedClothesTable()
end)

CreateThread(function()
    Wait(250)
    EnsureSavedClothesTable()
end)

AddEventHandler('onResourceStart', function(resourceName)
    if resourceName ~= 'ox_inventory' then
        return
    end

    RefreshOxInventoryItemNames()
end)

AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= 'ox_inventory' then
        return
    end

    oxInventoryItemNames = nil
end)

RegisterNetEvent('BlankaaCreator:debugShopPing')
AddEventHandler('BlankaaCreator:debugShopPing', function(payload)
    local source = source
    DebugShopServer('debugShopPing', {
        source = source,
        payload = payload,
        resource = GetCurrentResourceName()
    })

    TriggerClientEvent('BlankaaCreator:debugShopPong', source, {
        resource = GetCurrentResourceName(),
        source = source,
        payload = payload
    })
end)


local function LoadSkinDataByIdentifier(identifier, cb)
    local normalizedIdentifier = tostring(identifier or '')
    if normalizedIdentifier == '' then
        cb(nil)
        return
    end

    MySQL.query('SELECT skin FROM users WHERE identifier = ?', { normalizedIdentifier }, function(result)
        if result and result[1] and result[1].skin and result[1].skin ~= '' and result[1].skin ~= 'null' then
            local ok, skinData = pcall(json.decode, result[1].skin)
            if ok and type(skinData) == 'table' then
                cb(skinData)
                return
            end
        end

        cb(nil)
    end)
end

local function GetShopRootConfig(shopType)
    local normalizedShopType = tostring(shopType or ''):lower()
    if normalizedShopType == 'tattoo' then
        return CreatorConfig and CreatorConfig.TattooShop or nil, 'tattoo'
    end

    return CreatorConfig and CreatorConfig.Barber or nil, 'barber'
end

local DEFAULT_CHARACTER_SERVICE_CONFIG = {
    barber = {
        enabled = false,
        jobName = 'barber',
        permission = 'knowledge.barber.service',
        requireOnDutyForFallback = false,
        allowSelfServiceWhenNoEmployees = true,
    },
    tattoo = {
        enabled = false,
        jobName = 'tattoo',
        permission = 'knowledge.tattoo.service',
        requireOnDutyForFallback = false,
        allowSelfServiceWhenNoEmployees = true,
    },
}

local function GetRuntimeCharacterServicesConfig()
    local serverMenuConfig = type(GlobalState.LP_ServerMenuConfig) == 'table' and GlobalState.LP_ServerMenuConfig or {}
    return type(serverMenuConfig.characterServices) == 'table' and serverMenuConfig.characterServices or {}
end

local function GetShopJobModeConfig(shopType)
    local normalizedShopType = tostring(shopType or 'barber'):lower()
    local defaultConfig = DEFAULT_CHARACTER_SERVICE_CONFIG[normalizedShopType] or DEFAULT_CHARACTER_SERVICE_CONFIG.barber
    local runtimeConfig = GetRuntimeCharacterServicesConfig()
    local shopConfig = type(runtimeConfig[normalizedShopType]) == 'table' and runtimeConfig[normalizedShopType] or {}

    return {
        Enabled = shopConfig.enabled == true,
        JobName = tostring(shopConfig.jobName or defaultConfig.jobName or ''),
        Permission = tostring(defaultConfig.permission or ''),
        RequireOnDutyForFallback = shopConfig.requireOnDutyForFallback == true,
        AllowSelfServiceWhenNoEmployees = shopConfig.allowSelfServiceWhenNoEmployees ~= false,
    }
end

local function GetShopPaymentConfig(shopType)
    local shopConfig = GetShopRootConfig(shopType)
    return shopConfig and shopConfig.Payment or nil
end

local function CountOnlinePlayersInJob(jobName, requireOnDuty)
    local normalizedJobName = tostring(jobName or '')
    if normalizedJobName == '' then
        return 0
    end

    if requireOnDuty == true and GetResourceState('lpCore') == 'started' and exports.lpCore and exports.lpCore.GetDutyPlayerCount then
        local ok, count = pcall(function()
            return exports.lpCore:GetDutyPlayerCount(normalizedJobName)
        end)

        if ok then
            return tonumber(count) or 0
        end
    end

    if GetResourceState('lpCore') == 'started' and exports.lpCore and exports.lpCore.GetPlayersInJob then
        local ok, players = pcall(function()
            return exports.lpCore:GetPlayersInJob(normalizedJobName)
        end)

        if ok and type(players) == 'table' then
            return #players
        end
    end

    local count = 0
    for _, playerId in ipairs(ESX.GetPlayers()) do
        local xTarget = ESX.GetPlayerFromId(playerId)
        if xTarget and xTarget.job and xTarget.job.name == normalizedJobName then
            count = count + 1
        end
    end

    return count
end

local function SourceHasJobPermission(source, permission, jobName)
    local normalizedPermission = tostring(permission or '')
    if normalizedPermission == '' then
        return true
    end

    if GetResourceState('lpCore') == 'started' and exports.lpCore and exports.lpCore.PlayerHasJobPermission then
        local ok, allowed = pcall(function()
            return exports.lpCore:PlayerHasJobPermission(source, normalizedPermission, jobName)
        end)

        if ok then
            return allowed == true
        end
    end

    return false
end

local function GetShopInteractionState(source, shopType)
    local xPlayer = ESX.GetPlayerFromId(source)
    local jobMode = GetShopJobModeConfig(shopType)
    local normalizedShopType = tostring(shopType or 'barber'):lower()

    if type(jobMode) ~= 'table' or jobMode.Enabled ~= true then
        return {
            shopType = normalizedShopType,
            mode = 'self',
            enabled = false,
            fallbackActive = false,
            authorized = false,
            jobName = nil,
            permission = nil,
        }
    end

    local jobName = tostring(jobMode.JobName or '')
    local permission = tostring(jobMode.Permission or '')
    local onlineEmployees = CountOnlinePlayersInJob(jobName, jobMode.RequireOnDutyForFallback == true)
    local fallbackActive = jobMode.AllowSelfServiceWhenNoEmployees ~= false and onlineEmployees <= 0
    local isEmployee = xPlayer and xPlayer.job and xPlayer.job.name == jobName
    local hasPermission = isEmployee and SourceHasJobPermission(source, permission, jobName)

    return {
        shopType = normalizedShopType,
        mode = fallbackActive and 'self' or ((isEmployee and hasPermission) and 'service' or 'locked'),
        enabled = true,
        fallbackActive = fallbackActive,
        authorized = isEmployee and hasPermission,
        onlineEmployees = onlineEmployees,
        jobName = jobName,
        permission = permission,
        lockedMessage = tostring(jobMode.LockedMessage or ((normalizedShopType == 'tattoo') and 'Un tatoueur doit vous prendre en charge.' or 'Un coiffeur doit vous prendre en charge.')),
    }
end

ESX.RegisterServerCallback('BlankaaCreator:getShopInteractionState', function(source, cb, shopType)
    cb(GetShopInteractionState(source, shopType))
end)

ESX.RegisterServerCallback('BlankaaCreator:getServiceTargetSkin', function(source, cb, payload)
    payload = type(payload) == 'table' and payload or {}

    local targetSource = tonumber(payload.targetSource)
    local interactionState = GetShopInteractionState(source, payload.shopType)
    if interactionState.mode ~= 'service' or not targetSource or targetSource <= 0 then
        cb({ success = false, message = 'Acces refuse' })
        return
    end

    local xTarget = ESX.GetPlayerFromId(targetSource)
    if not xTarget or not xTarget.identifier then
        cb({ success = false, message = 'Joueur introuvable' })
        return
    end

    LoadSkinDataByIdentifier(xTarget.identifier, function(skinData)
        cb({
            success = type(skinData) == 'table',
            skin = skinData,
            targetSource = targetSource,
            targetName = GetPlayerName(targetSource),
            jobName = interactionState.jobName,
            shopType = interactionState.shopType,
        })
    end)
end)

local function giveStarterItems(source)
    if GetResourceState('ox_inventory') ~= 'started' then
        return
    end

    exports.ox_inventory:AddItem(source, 'bread', 10)
    exports.ox_inventory:AddItem(source, 'water', 10)
    exports.ox_inventory:AddItem(source, 'bmx', 1)
    exports.ox_inventory:AddItem(source, 'skateboard', 1)
    exports.ox_inventory:AddItem(source, 'phone', 1)
end

local function generateSSN()
    local ssn = ""
    for _ = 1, 11 do
        ssn = ssn .. tostring(math.random(0, 9))
    end
    return ssn
end

AddEventHandler('esx:playerLoaded', function(playerId, xPlayer, isNew)
    if isNew then
        if creatorCompleted[playerId] then
            return
        end
        Wait(2000)
        TriggerClientEvent('BlankaaCreator:openCreator', playerId, true, true)
    else
        if GetResourceState('illenium-appearance') == 'started' then
            return
        end
        local identifier = xPlayer.identifier
        MySQL.query('SELECT skin FROM users WHERE identifier = ?', {identifier}, function(result)
            if result[1] and result[1].skin and result[1].skin ~= "" and result[1].skin ~= "null" then
                local skin = json.decode(result[1].skin)
                if skin then
                    TriggerClientEvent('BlankaaCreator:loadCharacter', playerId, skin)
                end
            end
        end)

        AddEventHandler('playerDropped', function()
            local source = source
            creatorCompleted[source] = nil
        end)
    end
end)

RegisterServerEvent('BlankaaCreator:saveCharacterData')
AddEventHandler('BlankaaCreator:saveCharacterData', function(data)
    local source = source
    local xPlayer = ESX.GetPlayerFromId(source)

    local identifier

    if xPlayer then
        identifier = xPlayer.identifier
    else
        local pendingIdentifier = exports['esx_multicharacter'] and exports['esx_multicharacter']:GetPendingIdentifier(source)
        if pendingIdentifier then
            identifier = pendingIdentifier
        else
            return
        end
    end

    if type(data.appearance) == 'table' then
        data.skin.appearance = data.appearance
    end

    local function applyUpdate()
        MySQL.update('UPDATE users SET firstname = ?, lastname = ?, dateofbirth = ?, sex = ?, height = ?, skin = ? WHERE identifier = ?', {
        data.firstname or 'John',
        data.lastname or 'Doe',
        data.dateofbirth or '01/01/1990',
        data.sex or 'm',
        data.height or 175,
        json.encode(data.skin),
        identifier
        }, function(affectedRows)
            if affectedRows > 0 then
                if xPlayer then
                    xPlayer.set('firstName', data.firstname)
                    xPlayer.set('lastName', data.lastname)
                    xPlayer.setName(data.firstname .. ' ' .. data.lastname)
                    xPlayer.set('dateofbirth', data.dateofbirth)
                    xPlayer.set('sex', data.sex)
                    xPlayer.set('height', data.height)
                end

                creatorCompleted[source] = true
                pendingIdentitySave[source] = nil
                TriggerEvent('esx_multicharacter:registrationComplete', source, data)

                giveStarterItems(source)

                TriggerClientEvent('esx:showNotification', source, 'Personnage créé avec succès !')
                TriggerClientEvent('BlankaaCreator:characterSaved', source)
            else
                pendingIdentitySave[source] = { identifier = identifier, data = data }
                creatorCompleted[source] = true
                TriggerEvent('esx_multicharacter:registrationComplete', source, data)
                SetTimeout(1500, function()
                    local pending = pendingIdentitySave[source]
                    if not pending then
                        return
                    end
                    MySQL.update('UPDATE users SET firstname = ?, lastname = ?, dateofbirth = ?, sex = ?, height = ?, skin = ? WHERE identifier = ?', {
                        pending.data.firstname or 'John',
                        pending.data.lastname or 'Doe',
                        pending.data.dateofbirth or '01/01/1990',
                        pending.data.sex or 'm',
                        pending.data.height or 175,
                        json.encode(pending.data.skin),
                        pending.identifier
                    }, function(retryRows)
                        if retryRows and retryRows > 0 then
                            pendingIdentitySave[source] = nil
                            creatorCompleted[source] = true
                            giveStarterItems(source)
                            TriggerClientEvent('esx:showNotification', source, 'Personnage créé avec succès !')
                            TriggerClientEvent('BlankaaCreator:characterSaved', source)
                        else
                            TriggerClientEvent('esx:showNotification', source, '~r~Erreur lors de la création du personnage')
                        end
                    end)
                end)
            end
        end)
    end

    applyUpdate()
end)

RegisterServerEvent('BlankaaCreator:requestCharacterSkin')
AddEventHandler('BlankaaCreator:requestCharacterSkin', function()
    local source = source
    local xPlayer = ESX.GetPlayerFromId(source)

    local identifier

    if xPlayer then
        identifier = xPlayer.identifier
    end

    if not identifier or not identifier:find('^char%d+:') then
        local pendingIdentifier = exports['esx_multicharacter'] and exports['esx_multicharacter']:GetPendingIdentifier(source)
        if pendingIdentifier then
            identifier = pendingIdentifier
        end
    end

    if not identifier then
        return
    end

    MySQL.query('SELECT skin FROM users WHERE identifier = ?', {identifier}, function(result)
        if result[1] and result[1].skin then
            local skinData = json.decode(result[1].skin)
            TriggerClientEvent('BlankaaCreator:loadCharacter', source, skinData)
        else
            if not creatorCompleted[source] then
                TriggerClientEvent('esx:showNotification', source, '~r~Aucune apparence trouvée')
            end
        end
    end)
end)

RegisterServerEvent('BlankaaCreator:saveCurrentAppearanceState')
AddEventHandler('BlankaaCreator:saveCurrentAppearanceState', function(payload)
    local source = source
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer or not xPlayer.identifier then
        return
    end

    payload = type(payload) == 'table' and payload or {}

    local appearance = type(payload.appearance) == 'table' and payload.appearance or {}
    local skin = type(payload.skin) == 'table' and payload.skin or {}
    if type(payload.tattoos) == 'table' then
        skin.tattoos = payload.tattoos
    end

    if type(appearance) == 'table' then
        skin.appearance = appearance
    end
    MySQL.update('UPDATE users SET skin = ? WHERE identifier = ?', {
        json.encode(skin),
        xPlayer.identifier
    })
end)

RegisterServerEvent('BlankaaCreator:saveBarberAppearance')
AddEventHandler('BlankaaCreator:saveBarberAppearance', function(payload, accountId, noPayment, bankIban)
    local source = source
    DebugShopServer('saveBarberAppearance', {
        source = source,
        accountId = accountId,
        noPayment = noPayment,
        hasPayload = type(payload) == 'table'
    })

    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then
        return
    end

    payload = type(payload) == 'table' and payload or {}

    local serviceData = type(payload.service) == 'table' and payload.service or nil
    local serviceTargetSource = serviceData and tonumber(serviceData.targetSource) or nil
    local requestedShopType = serviceData and serviceData.shopType or payload.shopType or ((type(payload.tattoos) == 'table') and 'tattoo' or 'barber')
    local interactionState = serviceTargetSource and GetShopInteractionState(source, requestedShopType) or nil

    local identifier = xPlayer.identifier
    local saveTargetSource = source
    local saveTargetName = GetPlayerName(source)

    if serviceTargetSource then
        if not interactionState or interactionState.mode ~= 'service' then
            TriggerClientEvent('BlankaaCreator:barberPaymentFailed', source, '~r~Acces refuse')
            return
        end

        local xTarget = ESX.GetPlayerFromId(serviceTargetSource)
        if not xTarget or not xTarget.identifier then
            TriggerClientEvent('BlankaaCreator:barberPaymentFailed', source, '~r~Client introuvable')
            return
        end

        identifier = xTarget.identifier
        saveTargetSource = serviceTargetSource
        saveTargetName = GetPlayerName(serviceTargetSource)
    end

    if not identifier then
        return
    end

    local appearance = payload.appearance or {}
    local skin = payload.skin or {}

    if type(skin) ~= 'table' then
        skin = {}
    end

    if payload.tattoos and type(payload.tattoos) == 'table' then
        skin.tattoos = payload.tattoos
    end

    local paymentCfg = GetShopPaymentConfig(requestedShopType) or {}
    local price = math.floor(tonumber(paymentCfg.Price) or 0)
    local paymentEnabled = paymentCfg.Enabled ~= false and price > 0
    local skipPayment = noPayment == true and IsAdminPlayer(xPlayer)

    if paymentEnabled and not skipPayment then
        local account = NormalizeAccount(accountId)
        if account == 'bank' and bankIban and tostring(bankIban) ~= '' and GetResourceState('BlankaaBank') == 'started' and exports['BlankaaBank'] and exports['BlankaaBank'].chargeCardPaymentFromIban then
            local ok, success, message = pcall(function()
                return exports['BlankaaBank']:chargeCardPaymentFromIban(source, tostring(bankIban), price, 'Paiement coiffeur', 'BlankaaCreator:barber')
            end)

            if not ok or not success then
                TriggerClientEvent('BlankaaCreator:barberPaymentFailed', source, '~r~' .. tostring(message or 'Paiement refusé'))
                return
            end
        else
            local funds = GetFunds(source, account)
            if funds < price then
                TriggerClientEvent('BlankaaCreator:barberPaymentFailed', source, '~r~Vous n\'avez pas assez d\'argent')
                return
            end

            if not RemoveFunds(source, account, price) then
                TriggerClientEvent('BlankaaCreator:barberPaymentFailed', source, '~r~Paiement refusé')
                return
            end
        end
    end

    if type(appearance) == 'table' then
        skin.appearance = appearance
    end
    MySQL.update('UPDATE users SET skin = ? WHERE identifier = ?', {
        json.encode(skin),
        identifier
    }, function()
        LoadSkinDataByIdentifier(identifier, function(savedSkin)
                if type(savedSkin) == 'table' then
                    TriggerClientEvent('BlankaaCreator:loadCharacter', saveTargetSource, savedSkin)

                    if source ~= saveTargetSource then
                        TriggerClientEvent('BlankaaCreator:service:applyTargetSkin', source, saveTargetSource, savedSkin)
                    end
                end

                if paymentEnabled and not skipPayment then
                    if source ~= saveTargetSource then
                        TriggerClientEvent('esx:showNotification', source, ('~g~Vous avez payé %s$ pour %s'):format(price, tostring(saveTargetName or 'le client')))
                        TriggerClientEvent('esx:showNotification', saveTargetSource, ('~g~Votre apparence a été sauvegardée par %s'):format(GetPlayerName(source) or 'un employe'))
                    else
                        TriggerClientEvent('esx:showNotification', source, ('~g~Vous avez payé %s$ et sauvegardé votre apparence'):format(price))
                    end
                else
                    if source ~= saveTargetSource then
                        TriggerClientEvent('esx:showNotification', source, ('~g~Apparence de %s sauvegardée'):format(tostring(saveTargetName or 'le client')))
                        TriggerClientEvent('esx:showNotification', saveTargetSource, ('~g~Votre apparence a été sauvegardée par %s'):format(GetPlayerName(source) or 'un employe'))
                    else
                        TriggerClientEvent('esx:showNotification', source, '~g~Apparence sauvegardée')
                    end
                end

                TriggerClientEvent('BlankaaCreator:barberSaved', source, serviceTargetSource)
            end)
    end)
end)

ESX.RegisterServerCallback('BlankaaCreator:getSavedClothes', function(source, cb)
    local characterIdentifier = ResolveIdentifier(source)
    if not characterIdentifier then
        cb({ male = {}, female = {} })
        return
    end

    local male = {}
    local female = {}

    MySQL.query('SELECT id, sex, name, top_drawable, top_texture, pants_drawable, pants_texture, shoes_drawable, shoes_texture, outfit_data, price FROM lpcharacter_saved_clothes WHERE identifier = ? ORDER BY id DESC', {
        characterIdentifier
    }, function(rows)
        if type(rows) == 'table' then
            for _, row in ipairs(rows) do
                local item = MapSavedClotheRow(row)
                if item.sex == 'f' then
                    female[#female + 1] = item
                else
                    male[#male + 1] = item
                end
            end
        end
        cb({ male = male, female = female })
    end)
end)

ESX.RegisterServerCallback('BlankaaCreator:getPreviewImageManifest', function(source, cb)
    cb(BuildPreviewImageManifestFromUploads())
end)

ESX.RegisterServerCallback('BlankaaCreator:canEditItemPrices', function(source, cb)
    local _, xPlayer = ResolveIdentifier(source)
    cb(HasLpCoreStaffAction(source, 'CharacterShop', 'edit_item_prices', IsAdminPlayer(xPlayer)))
end)

ESX.RegisterServerCallback('BlankaaCreator:getItemPrices', function(source, cb, payload)
    payload = type(payload) == 'table' and payload or {}

    local _, xPlayer = ResolveIdentifier(source)
    if not HasLpCoreStaffAction(source, 'CharacterShop', 'view_item_prices', IsAdminPlayer(xPlayer)) then
        cb({})
        return
    end

    local sex = NormalizeSex(payload.sex)
    local category = NormalizeShopCategory(payload.category)
    local maxDrawable = math.max(0, math.floor(tonumber(payload.maxDrawable) or 0))
    if not category then
        cb({})
        return
    end

    MySQL.query('SELECT drawable, texture, price FROM lpcharacter_item_prices WHERE sex = ? AND category = ?', {
        sex,
        category
    }, function(rows)
        local prices = {}
        local existingKeys = {}
        if type(rows) == 'table' then
            for _, row in ipairs(rows) do
                local drawable = math.floor(tonumber(row.drawable) or 0)
                local texture = math.floor(tonumber(row.texture) or 0)
                local price = math.floor(tonumber(row.price) or 0)
                if price <= 0 then
                    price = ComputeUniqueItemPrice(sex, category, drawable, texture)
                    MySQL.update('UPDATE lpcharacter_item_prices SET price = ?, updated_at = CURRENT_TIMESTAMP WHERE sex = ? AND category = ? AND drawable = ? AND texture = ?', {
                        price,
                        sex,
                        category,
                        drawable,
                        texture
                    })
                end
                local key = tostring(drawable) .. ':' .. tostring(texture)
                prices[key] = price
                existingKeys[key] = true
            end
        end

        if maxDrawable > 0 then
            for drawable = 0, (maxDrawable - 1) do
                local key = tostring(drawable) .. ':0'
                if not existingKeys[key] then
                    local generatedPrice = ComputeUniqueItemPrice(sex, category, drawable, 0)
                    prices[key] = generatedPrice

                    MySQL.update('INSERT INTO lpcharacter_item_prices (sex, category, drawable, texture, price, updated_by) VALUES (?, ?, ?, ?, ?, ?) ON DUPLICATE KEY UPDATE price = VALUES(price), updated_at = CURRENT_TIMESTAMP', {
                        sex,
                        category,
                        drawable,
                        0,
                        generatedPrice,
                        'auto'
                    })
                end
            end
        end

        cb(prices)
    end)
end)

ESX.RegisterServerCallback('BlankaaCreator:setItemPrice', function(source, cb, payload)
    payload = type(payload) == 'table' and payload or {}

    local _, xPlayer = ResolveIdentifier(source)
    if not HasLpCoreStaffAction(source, 'CharacterShop', 'edit_item_prices', IsAdminPlayer(xPlayer)) then
        cb({ success = false, message = 'Non autorisé' })
        return
    end

    local sex = NormalizeSex(payload.sex)
    local category = NormalizeShopCategory(payload.category)
    local drawable = math.floor(tonumber(payload.drawable) or -1)
    local texture = math.floor(tonumber(payload.texture) or 0)
    local price = math.max(0, math.floor(tonumber(payload.price) or 0))

    if not category or drawable < -1 then
        cb({ success = false, message = 'Paramètres invalides' })
        return
    end

    local updatedBy = xPlayer and xPlayer.identifier or nil

    MySQL.update('INSERT INTO lpcharacter_item_prices (sex, category, drawable, texture, price, updated_by) VALUES (?, ?, ?, ?, ?, ?) ON DUPLICATE KEY UPDATE price = VALUES(price), updated_by = VALUES(updated_by), updated_at = CURRENT_TIMESTAMP', {
        sex,
        category,
        drawable,
        texture,
        price,
        updatedBy
    }, function(affectedRows)
        if (affectedRows or 0) > 0 then
            emitCharacterLog('LPCHARACTER_SET_ITEM_PRICE', {
                playerSource = source,
                message = ('Prix vêtement modifié: %s'):format(category),
                sex = sex,
                category = category,
                drawable = drawable,
                texture = texture,
                price = price
            })
        end
        cb({ success = (affectedRows or 0) > 0, price = price })
    end)
end)

ESX.RegisterServerCallback('BlankaaCreator:saveSavedClothe', function(source, cb, payload)
    local characterIdentifier = ResolveIdentifier(source)
    if not characterIdentifier then
        cb({ success = false, message = 'Identifier introuvable' })
        return
    end

    payload = type(payload) == 'table' and payload or {}

    local sex = NormalizeSex(payload.sex)
    local top = math.max(0, math.floor(tonumber(payload.top) or 0))
    local topTexture = math.max(0, math.floor(tonumber(payload.topTexture) or 0))
    local pants = math.max(0, math.floor(tonumber(payload.pants) or 0))
    local pantsTexture = math.max(0, math.floor(tonumber(payload.pantsTexture) or 0))
    local shoes = math.max(0, math.floor(tonumber(payload.shoes) or 0))
    local shoesTexture = math.max(0, math.floor(tonumber(payload.shoesTexture) or 0))
    local encodedOutfitData = nil
    if type(payload.outfitData) == 'table' then
        local ok, encoded = pcall(json.encode, payload.outfitData)
        if ok and encoded then
            encodedOutfitData = encoded
        end
    end
    local price = math.max(0, math.floor(tonumber(payload.price) or 0))
    local name = tostring(payload.name or '')
    if name == '' then
        name = 'Tenue ' .. tostring(os.time())
    end

    MySQL.insert('INSERT INTO lpcharacter_saved_clothes (identifier, sex, name, top_drawable, top_texture, pants_drawable, pants_texture, shoes_drawable, shoes_texture, outfit_data, price) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)', {
        characterIdentifier,
        sex,
        name,
        top,
        topTexture,
        pants,
        pantsTexture,
        shoes,
        shoesTexture,
        encodedOutfitData,
        price
    }, function(insertId)
        local savedItem = {
            clotheId = tonumber(insertId) or 0,
            name = name,
            top = top,
            topTexture = topTexture,
            pants = pants,
            pantsTexture = pantsTexture,
            shoes = shoes,
            shoesTexture = shoesTexture,
            outfitData = type(payload.outfitData) == 'table' and payload.outfitData or nil,
            price = price,
            sex = sex
        }

        local grantedOutfitItem = false
        local grantMessage = nil

        if insertId then
            local outfitItemData = BuildSavedOutfitInventoryItem({
                id = insertId,
                name = name,
                top_drawable = top,
                top_texture = topTexture,
                pants_drawable = pants,
                pants_texture = pantsTexture,
                shoes_drawable = shoes,
                shoes_texture = shoesTexture,
                outfit_data = encodedOutfitData,
                price = price,
                sex = sex,
            })

            if outfitItemData and CanCarryShopItem(source, outfitItemData.itemName, outfitItemData.metadata) then
                grantedOutfitItem = GiveShopItem(source, outfitItemData.itemName, outfitItemData.metadata)
                if not grantedOutfitItem then
                    grantMessage = 'Impossible d\'ajouter l\'item de tenue à l\'inventaire'
                end
            else
                grantMessage = 'Inventaire plein, item de tenue non ajouté'
            end
        end

        if grantedOutfitItem then
            TriggerClientEvent('esx:showNotification', source, '~g~Item de tenue ajouté à votre inventaire')
        elseif grantMessage then
            TriggerClientEvent('esx:showNotification', source, ('~y~%s'):format(grantMessage))
        end

        cb({
            success = insertId ~= nil,
            item = savedItem,
            grantedOutfitItem = grantedOutfitItem,
            message = grantMessage
        })

        if insertId then
            emitCharacterLog('LPCHARACTER_SAVE_OUTFIT', {
                playerSource = source,
                message = ('Tenue sauvegardée: %s'):format(name),
                identifier = characterIdentifier,
                clotheId = tonumber(insertId) or 0,
                name = name,
                sex = sex,
                price = price,
                grantedOutfitItem = grantedOutfitItem == true
            })
        end
    end)
end)

ESX.RegisterServerCallback('BlankaaCreator:deleteSavedClothe', function(source, cb, payload)
    local characterIdentifier = ResolveIdentifier(source)
    if not characterIdentifier then
        cb({ success = false, message = 'Identifier introuvable' })
        return
    end

    local clotheId = math.floor(tonumber(payload and payload.clotheId) or 0)
    if clotheId <= 0 then
        cb({ success = false, message = 'Tenue invalide' })
        return
    end

    MySQL.update('DELETE FROM lpcharacter_saved_clothes WHERE id = ? AND identifier = ?', {
        clotheId,
        characterIdentifier
    }, function(affectedRows)
        if (affectedRows or 0) > 0 then
            emitCharacterLog('LPCHARACTER_DELETE_OUTFIT', {
                playerSource = source,
                message = ('Tenue supprimée #%s'):format(tostring(clotheId)),
                identifier = characterIdentifier,
                clotheId = clotheId
            })
        end
        cb({ success = (affectedRows or 0) > 0 })
    end)
end)

ESX.RegisterServerCallback('BlankaaCreator:duplicateSavedClothe', function(source, cb, payload)
    local characterIdentifier = ResolveIdentifier(source)
    if not characterIdentifier then
        cb({ success = false, message = 'Identifier introuvable' })
        return
    end

    local clotheId = math.floor(tonumber(payload and payload.clotheId) or 0)
    if clotheId <= 0 then
        cb({ success = false, message = 'Tenue invalide' })
        return
    end

    MySQL.query('SELECT id, sex, name, top_drawable, top_texture, pants_drawable, pants_texture, shoes_drawable, shoes_texture, outfit_data, price FROM lpcharacter_saved_clothes WHERE id = ? AND identifier = ? LIMIT 1', {
        clotheId,
        characterIdentifier
    }, function(rows)
        if not rows or not rows[1] then
            cb({ success = false, message = 'Tenue introuvable' })
            return
        end

        local row = rows[1]
        local sex = NormalizeSex(row.sex)
        local name = tostring(row.name or 'Tenue') .. ' (Copie)'
        local top = tonumber(row.top_drawable) or 0
        local topTexture = tonumber(row.top_texture) or 0
        local pants = tonumber(row.pants_drawable) or 0
        local pantsTexture = tonumber(row.pants_texture) or 0
        local shoes = tonumber(row.shoes_drawable) or 0
        local shoesTexture = tonumber(row.shoes_texture) or 0
        local decodedOutfitData = DecodeSavedOutfitData(row.outfit_data)
        local price = tonumber(row.price) or 0

        MySQL.insert('INSERT INTO lpcharacter_saved_clothes (identifier, sex, name, top_drawable, top_texture, pants_drawable, pants_texture, shoes_drawable, shoes_texture, outfit_data, price) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)', {
            characterIdentifier,
            sex,
            name,
            top,
            topTexture,
            pants,
            pantsTexture,
            shoes,
            shoesTexture,
            row.outfit_data,
            price
        }, function(insertId)
            if insertId then
                emitCharacterLog('LPCHARACTER_DUPLICATE_OUTFIT', {
                    playerSource = source,
                    message = ('Tenue dupliquée: %s'):format(name),
                    identifier = characterIdentifier,
                    sourceClotheId = clotheId,
                    newClotheId = tonumber(insertId) or 0,
                    name = name
                })
            end
            cb({
                success = insertId ~= nil,
                item = {
                    clotheId = tonumber(insertId) or 0,
                    name = name,
                    top = top,
                    topTexture = topTexture,
                    pants = pants,
                    pantsTexture = pantsTexture,
                    shoes = shoes,
                    shoesTexture = shoesTexture,
                    outfitData = decodedOutfitData,
                    price = price,
                    sex = sex
                }
            })
        end)
    end)
end)

ESX.RegisterServerCallback('BlankaaCreator:buySavedClothe', function(source, cb, payload)
    local characterIdentifier, xPlayer = ResolveIdentifier(source)
    if not characterIdentifier then
        cb({ success = false, message = 'Identifier introuvable' })
        return
    end

    payload = type(payload) == 'table' and payload or {}
    local clotheId = math.floor(tonumber(payload.clotheId) or 0)
    local skipPayment = payload.noPayment == true and IsAdminPlayer(xPlayer)

    MySQL.query('SELECT id, sex, name, top_drawable, top_texture, pants_drawable, pants_texture, shoes_drawable, shoes_texture, outfit_data, price FROM lpcharacter_saved_clothes WHERE id = ? AND identifier = ? LIMIT 1', {
        clotheId,
        characterIdentifier
    }, function(rows)
        if not rows or not rows[1] then
            cb({ success = false, message = 'Tenue introuvable' })
            return
        end

        local row = rows[1]
        local price = math.max(0, math.floor(tonumber(row.price) or 0))
        local outfitItemData = BuildSavedOutfitInventoryItem(row)
        if not outfitItemData then
            cb({ success = false, message = 'Item de tenue invalide' })
            TriggerClientEvent('esx:showNotification', source, '~r~Item de tenue invalide')
            return
        end

        if not CanCarryShopItem(source, outfitItemData.itemName, outfitItemData.metadata) then
            cb({ success = false, message = 'Inventaire plein' })
            TriggerClientEvent('esx:showNotification', source, '~r~Inventaire plein, achat annulé')
            return
        end

        local chargedAccount = nil
        if not skipPayment and price > 0 then
            local paid
            paid, chargedAccount = TryTakeMoneyOrBank(source, price)
            if not paid then
                cb({ success = false, message = 'Fonds insuffisants' })
                TriggerClientEvent('esx:showNotification', source, '~r~Vous n\'avez pas assez d\'argent')
                return
            end
        end

        local grantedOutfitItem = GiveShopItem(source, outfitItemData.itemName, outfitItemData.metadata)
        if not grantedOutfitItem then
            if not skipPayment and price > 0 and chargedAccount then
                AddFunds(source, chargedAccount, price)
            end

            cb({ success = false, message = 'Impossible d\'ajouter l\'item de tenue' })
            TriggerClientEvent('esx:showNotification', source, '~r~Impossible d\'ajouter l\'item de tenue')
            return
        end

        cb({ success = true, item = MapSavedClotheRow(row), grantedItems = 1, grantedOutfitItem = true })
        emitCharacterLog('LPCHARACTER_BUY_SAVED_OUTFIT', {
            playerSource = source,
            message = ('Tenue récupérée: %s'):format(tostring(row.name or clotheId)),
            identifier = characterIdentifier,
            clotheId = clotheId,
            price = price,
            skipPayment = skipPayment == true,
            chargedAccount = chargedAccount
        })
        if price > 0 and not skipPayment then
            TriggerClientEvent('esx:showNotification', source, ('~g~Tenue récupérée pour %s$'):format(price))
        else
            TriggerClientEvent('esx:showNotification', source, '~g~Tenue récupérée')
        end

        TriggerClientEvent('esx:showNotification', source, '~g~Item de tenue ajouté à votre inventaire')
    end)
end)

RegisterNetEvent('BlankaaCreator:processShopPayment')
AddEventHandler('BlankaaCreator:processShopPayment', function(paymentType, payload)
    local source = source
    local characterIdentifier, xPlayer = ResolveIdentifier(source)
    if not xPlayer then
        return
    end

    payload = type(payload) == 'table' and payload or {}
    DebugShopServer('processShopPayment:input', {
        source = source,
        paymentType = paymentType,
        payload = payload
    })

    PushShopFlowDebug(source, 'input', {
        paymentType = paymentType,
        payload = payload
    })

    local totalPrice = math.max(0, math.floor(tonumber(payload.totalPrice) or 0))
    local skipPayment = payload.noPayment == true and IsAdminPlayer(xPlayer)
    local selectedAccount = NormalizeAccount(payload.paymentAccount)
    local selectedBankIban = tostring(payload.bankIban or '')
    local sex = NormalizeSex(payload.sex)
    local purchasedItems = ExtractPurchasedItems(paymentType, payload)
    local itemsToGrant = {}
    local chargedAccount = nil
    local chargedViaBankCard = false

        if paymentType ~= 'outfit' then
            for _, purchased in ipairs(purchasedItems) do
                local itemData = BuildInventoryItemData(sex, purchased.category, purchased.drawable, purchased.texture)
                if itemData then
                    itemsToGrant[#itemsToGrant + 1] = itemData
                end
        end
    end

    if paymentType ~= 'outfit' and #purchasedItems <= 0 then
        if paymentType == 'unique' then
            TriggerClientEvent('esx:showNotification', source, '~r~Achat unique refusé: aucun vêtement sélectionné')
        else
            TriggerClientEvent('esx:showNotification', source, '~r~Achat refusé: aucun vêtement sélectionné')
        end
        return
    end

    if paymentType == 'outfit' and not skipPayment and totalPrice <= 0 then
        TriggerClientEvent('esx:showNotification', source, '~r~Achat tenue refusé: aucun vêtement sélectionné')
        return
    end

    if paymentType ~= 'outfit' and #purchasedItems > 0 and #itemsToGrant <= 0 then
        if paymentType == 'unique' then
            local uniqueData = purchasedItems[1] or {}
            TriggerClientEvent('esx:showNotification', source,
                ('~r~Achat unique refusé: catégorie/drawable invalide (%s:%s)'):format(
                    tostring(uniqueData.category or 'nil'),
                    tostring(uniqueData.drawable or 'nil')
                )
            )
        else
            TriggerClientEvent('esx:showNotification', source, '~r~Achat refusé: item invalide ou catégorie non prise en charge')
        end
        return
    end

    for _, itemData in ipairs(itemsToGrant) do
        if not CanCarryShopItem(source, itemData.itemName, itemData.metadata) then
            if paymentType == 'unique' then
                TriggerClientEvent('esx:showNotification', source, '~r~Achat unique annulé: inventaire plein')
            else
                TriggerClientEvent('esx:showNotification', source, '~r~Inventaire plein, achat annulé')
            end
            return
        end
    end

    if not skipPayment and totalPrice > 0 then
        local paid = false

        if selectedAccount == 'bank' then
            if selectedBankIban ~= '' and GetResourceState('BlankaaBank') == 'started' and exports['BlankaaBank'] and exports['BlankaaBank'].chargeCardPaymentFromIban then
                local ok, success = pcall(function()
                    return exports['BlankaaBank']:chargeCardPaymentFromIban(source, selectedBankIban, totalPrice, 'Paiement boutique', 'BlankaaCreator:shop')
                end)
                paid = ok and success == true
                chargedViaBankCard = paid
            else
                local bankFunds = GetFunds(source, 'bank')
                if bankFunds >= totalPrice then
                    paid = RemoveFunds(source, 'bank', totalPrice)
                    if paid then
                        chargedAccount = 'bank'
                    end
                end
            end
        elseif selectedAccount == 'money' then
            local cashFunds = GetFunds(source, 'money')
            if cashFunds >= totalPrice then
                paid = RemoveFunds(source, 'money', totalPrice)
                if paid then
                    chargedAccount = 'money'
                end
            end
        else
            paid, chargedAccount = TryTakeMoneyOrBank(source, totalPrice)
        end

        if not paid then
            PushShopFlowDebug(source, 'payment_failed', {
                paymentType = paymentType,
                selectedAccount = selectedAccount,
                selectedBankIban = selectedBankIban,
                chargedAccount = chargedAccount,
                chargedViaBankCard = chargedViaBankCard,
                totalPrice = totalPrice
            })
            if paymentType == 'unique' then
                TriggerClientEvent('esx:showNotification', source, '~r~Achat unique refusé: fonds insuffisants')
            else
                TriggerClientEvent('esx:showNotification', source, '~r~Vous n\'avez pas assez d\'argent')
            end
            return
        end

        PushShopFlowDebug(source, 'payment_success', {
            paymentType = paymentType,
            selectedAccount = selectedAccount,
            selectedBankIban = selectedBankIban,
            chargedAccount = chargedAccount,
            chargedViaBankCard = chargedViaBankCard,
            totalPrice = totalPrice
        })
    end

    local grantedItems = 0
    local grantedList = {}

    for _, itemData in ipairs(itemsToGrant) do
        if itemData and GiveShopItem(source, itemData.itemName, itemData.metadata) then
            grantedItems = grantedItems + 1
            grantedList[#grantedList + 1] = itemData
        end
    end

    if #itemsToGrant > 0 and grantedItems < #itemsToGrant then
        PushShopFlowDebug(source, 'grant_failed', {
            paymentType = paymentType,
            grantedItems = grantedItems,
            expectedItems = #itemsToGrant,
            chargedAccount = chargedAccount,
            chargedViaBankCard = chargedViaBankCard
        })

        for _, itemData in ipairs(grantedList) do
            RemoveShopItem(source, itemData.itemName, itemData.metadata)
        end

        local refunded = false
        if not skipPayment and totalPrice > 0 and chargedAccount then
            refunded = AddFunds(source, chargedAccount, totalPrice)
        end

        if not skipPayment and totalPrice > 0 and chargedViaBankCard then
            if paymentType == 'unique' then
                TriggerClientEvent('esx:showNotification', source, '~r~Achat unique échoué: item non reçu, contactez un staff pour remboursement carte')
            else
                TriggerClientEvent('esx:showNotification', source, '~r~Achat échoué: item non reçu, contactez un staff pour remboursement carte')
            end
        elseif refunded then
            if paymentType == 'unique' then
                TriggerClientEvent('esx:showNotification', source, '~r~Achat unique échoué: remboursement effectué')
            else
                TriggerClientEvent('esx:showNotification', source, '~r~Achat échoué: aucun item reçu, remboursement effectué')
            end
        else
            if paymentType == 'unique' then
                TriggerClientEvent('esx:showNotification', source, '~r~Achat unique échoué: aucun item reçu')
            else
                TriggerClientEvent('esx:showNotification', source, '~r~Achat échoué: aucun item reçu')
            end
        end

        return
    end

    if totalPrice > 0 and not skipPayment then
        TriggerClientEvent('esx:showNotification', source, ('~g~Paiement validé: %s$'):format(totalPrice))
    else
        TriggerClientEvent('esx:showNotification', source, '~g~Action validée')
    end

    if grantedItems > 0 then
        if paymentType == 'unique' then
            local grantedItem = grantedList[1]
            local label = grantedItem and grantedItem.itemName or 'vêtement'
            TriggerClientEvent('esx:showNotification', source, ('~g~Achat unique réussi: %s ajouté à votre inventaire'):format(label))
        else
            TriggerClientEvent('esx:showNotification', source, ('~g~%s vêtement(s) ajouté(s) à votre inventaire'):format(grantedItems))
        end
    else
        if paymentType == 'unique' then
            TriggerClientEvent('esx:showNotification', source, '~y~Achat unique validé mais aucun vêtement à ajouter')
        else
            TriggerClientEvent('esx:showNotification', source, '~g~Aucun vêtement à ajouter pour cette action')
        end
    end

    emitCharacterLog('LPCHARACTER_PROCESS_SHOP_PAYMENT', {
        playerSource = source,
        message = ('Achat vêtements validé: %s'):format(tostring(paymentType)),
        identifier = characterIdentifier,
        paymentType = paymentType,
        totalPrice = totalPrice,
        skipPayment = skipPayment == true,
        selectedAccount = selectedAccount,
        selectedBankIban = selectedBankIban ~= '' and selectedBankIban or nil,
        chargedAccount = chargedAccount,
        chargedViaBankCard = chargedViaBankCard == true,
        grantedItems = grantedItems,
        purchasedItems = purchasedItems
    })

    local savedOutfitItem = nil
    if paymentType == 'outfit' and characterIdentifier then
        local savedOutfit = type(payload.savedOutfit) == 'table' and payload.savedOutfit or {}
        local encodedOutfitData = nil
        local name = tostring(savedOutfit.name or '')
        if name == '' then
            name = 'Tenue ' .. tostring(os.time())
        end

        local top = math.max(0, math.floor(tonumber(savedOutfit.top) or 0))
        local topTexture = math.max(0, math.floor(tonumber(savedOutfit.topTexture) or 0))
        local pants = math.max(0, math.floor(tonumber(savedOutfit.pants) or 0))
        local pantsTexture = math.max(0, math.floor(tonumber(savedOutfit.pantsTexture) or 0))
        local shoes = math.max(0, math.floor(tonumber(savedOutfit.shoes) or 0))
        local shoesTexture = math.max(0, math.floor(tonumber(savedOutfit.shoesTexture) or 0))
        local outfitPrice = math.max(0, math.floor(tonumber(savedOutfit.price) or totalPrice or 0))
        local outfitSex = NormalizeSex(savedOutfit.sex or payload.sex)

        if type(savedOutfit.outfitData) == 'table' then
            local ok, encoded = pcall(json.encode, savedOutfit.outfitData)
            if ok and encoded then
                encodedOutfitData = encoded
            end
        end

        local insertId = MySQL.insert.await('INSERT INTO lpcharacter_saved_clothes (identifier, sex, name, top_drawable, top_texture, pants_drawable, pants_texture, shoes_drawable, shoes_texture, outfit_data, price) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)', {
            characterIdentifier,
            outfitSex,
            name,
            top,
            topTexture,
            pants,
            pantsTexture,
            shoes,
            shoesTexture,
            encodedOutfitData,
            outfitPrice
        })

        if insertId then
            savedOutfitItem = {
                clotheId = tonumber(insertId) or 0,
                name = name,
                top = top,
                topTexture = topTexture,
                pants = pants,
                pantsTexture = pantsTexture,
                shoes = shoes,
                shoesTexture = shoesTexture,
                outfitData = type(savedOutfit.outfitData) == 'table' and savedOutfit.outfitData or nil,
                price = outfitPrice,
                sex = outfitSex,
            }
        end
    end

    if paymentType == 'outfit' then
        if type(savedOutfitItem) ~= 'table' or not savedOutfitItem.clotheId then
            local refunded = false
            if not skipPayment and totalPrice > 0 and chargedAccount then
                refunded = AddFunds(source, chargedAccount, totalPrice)
            end

            PushShopFlowDebug(source, 'outfit_save_failed', {
                paymentType = paymentType,
                totalPrice = totalPrice,
                chargedAccount = chargedAccount,
                chargedViaBankCard = chargedViaBankCard,
                refunded = refunded
            })

            if not skipPayment and totalPrice > 0 and chargedViaBankCard then
                TriggerClientEvent('esx:showNotification', source, '~r~Achat tenue échoué: contactez un staff pour remboursement carte')
            elseif refunded then
                TriggerClientEvent('esx:showNotification', source, '~r~Achat tenue échoué: remboursement effectué')
            else
                TriggerClientEvent('esx:showNotification', source, '~r~Achat tenue échoué: création impossible')
            end

            return
        end

        local outfitItemData = BuildSavedOutfitInventoryItem({
            id = savedOutfitItem.clotheId,
            name = savedOutfitItem.name,
            top_drawable = savedOutfitItem.top,
            top_texture = savedOutfitItem.topTexture,
            pants_drawable = savedOutfitItem.pants,
            pants_texture = savedOutfitItem.pantsTexture,
            shoes_drawable = savedOutfitItem.shoes,
            shoes_texture = savedOutfitItem.shoesTexture,
            outfit_data = savedOutfitItem.outfitData,
            price = savedOutfitItem.price,
            sex = savedOutfitItem.sex,
        })

        local outfitGrantMessage = nil
        local grantedOutfitItem = false

        if outfitItemData then
            if CanCarryShopItem(source, outfitItemData.itemName, outfitItemData.metadata) then
                grantedOutfitItem = GiveShopItem(source, outfitItemData.itemName, outfitItemData.metadata)
                if not grantedOutfitItem then
                    outfitGrantMessage = 'Impossible d\'ajouter l\'item de tenue à l\'inventaire'
                end
            else
                outfitGrantMessage = 'Inventaire plein, item de tenue non ajouté'
            end
        else
            outfitGrantMessage = 'Item de tenue introuvable dans ox_inventory'
        end

        if not grantedOutfitItem then
            MySQL.query.await('DELETE FROM lpcharacter_saved_clothes WHERE id = ? AND identifier = ?', {
                savedOutfitItem.clotheId,
                characterIdentifier
            })

            local refunded = false
            if not skipPayment and totalPrice > 0 and chargedAccount then
                refunded = AddFunds(source, chargedAccount, totalPrice)
            end

            PushShopFlowDebug(source, 'outfit_item_failed', {
                paymentType = paymentType,
                totalPrice = totalPrice,
                chargedAccount = chargedAccount,
                chargedViaBankCard = chargedViaBankCard,
                refunded = refunded,
                reason = outfitGrantMessage
            })

            if not skipPayment and totalPrice > 0 and chargedViaBankCard then
                TriggerClientEvent('esx:showNotification', source, '~r~Achat tenue échoué: contactez un staff pour remboursement carte')
            elseif refunded then
                TriggerClientEvent('esx:showNotification', source, ('~r~Achat tenue échoué: %s (remboursement effectué)'):format(outfitGrantMessage or 'item non reçu'))
            else
                TriggerClientEvent('esx:showNotification', source, ('~r~Achat tenue échoué: %s'):format(outfitGrantMessage or 'item non reçu'))
            end

            return
        end

        grantedItems = grantedItems + 1
        grantedList[#grantedList + 1] = outfitItemData
    end

    DebugShopServer('processShopPayment:success', {
        source = source,
        paymentType = paymentType,
        grantedItems = grantedItems,
        totalPrice = totalPrice,
        hasSavedOutfitItem = type(savedOutfitItem) == 'table'
    })

    PushShopFlowDebug(source, 'success', {
        paymentType = paymentType,
        grantedItems = grantedItems,
        totalPrice = totalPrice,
        selectedAccount = selectedAccount,
        selectedBankIban = selectedBankIban,
        chargedAccount = chargedAccount,
        chargedViaBankCard = chargedViaBankCard,
        hasSavedOutfitItem = type(savedOutfitItem) == 'table'
    })

    TriggerClientEvent('BlankaaCreator:shopPurchaseValidated', source, paymentType, grantedItems, savedOutfitItem)
end)

ESX.RegisterCommand('recreate', 'admin', function(xPlayer, args, showError)
    TriggerClientEvent('BlankaaCreator:openCreatorAdmin', xPlayer.source, true)
end, false, {help = 'Ouvrir le créateur de personnage'})

ESX.RegisterCommand('skin', 'admin', function(xPlayer, args, showError)
    local targetSource = xPlayer and xPlayer.source or source
    if type(args) == 'table' and args[1] ~= nil then
        local parsedTarget = tonumber(args[1])
        if parsedTarget and GetPlayerName(parsedTarget) then
            targetSource = parsedTarget
        end
    end

    TriggerClientEvent('BlankaaCreator:openCreatorSkin', targetSource, 'heritage', true)
end, false, {help = 'Ouvrir le menu skin (sans identité ni tenue)'})