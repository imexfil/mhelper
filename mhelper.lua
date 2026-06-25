script_name('Monser Helper')
script_author('exfil')
script_version('1.4')

local imgui = require 'imgui'
local inicfg = require 'inicfg'
local sampev = require 'samp.events'
local vkeys = require 'vkeys'
local encoding = require 'encoding'
local ffi = require 'ffi'

encoding.default = 'CP1251'
local u8 = encoding.UTF8

ffi.cdef[[
void keybd_event(unsigned char bVk, unsigned char bScan, unsigned long dwFlags, unsigned long dwExtraInfo);
]]

local CONFIG_NAME = 'mhelper'
local KEYEVENTF_KEYUP = 0x0002
local VK_Y = 0x59
local RESOURCE_DIR = getWorkingDirectory() .. '\\resource\\mhelper'
local GITHUB_RAW     = 'https://raw.githubusercontent.com/ixcili/mhelper/main/'
local UPDATE_VER_URL = GITHUB_RAW .. 'version.txt'
local UPDATE_LUA_URL = GITHUB_RAW .. 'mhelper.lua'
local UPDATE_TMP     = getWorkingDirectory() .. '\\mhelper_update.tmp'

local function checkForUpdates()
    lua_thread.create(function()
        local ok = pcall(downloadUrlToFile, UPDATE_VER_URL, UPDATE_TMP)
        if not ok then return end
        wait(1500)
        if not doesFileExist(UPDATE_TMP) then return end
        local f = io.open(UPDATE_TMP, 'r')
        if not f then return end
        local remoteVer = f:read('*l') or ''
        f:close()
        os.remove(UPDATE_TMP)
        remoteVer = remoteVer:match('^%s*(.-)%s*$')
        if remoteVer == '' or remoteVer == thisScript().version then return end
        sampAddChatMessage('[MHelper] ' .. u8('\xCE\xE1\xED\xE0\xF0\xF3\xE6\xE5\xED\xEE\x20\xEE\xE1\xED\xEE\xE2\xEB\xE5\xED\xE8\xE5\x20') .. remoteVer .. u8('\x2E\x20\xC7\xE0\xE3\xF0\xF3\xE6\xE0\xFE...'), 0xB78CFF)
        wait(500)
        local ok2 = pcall(downloadUrlToFile, UPDATE_LUA_URL, thisScript().path)
        if ok2 then
            wait(1000)
            sampAddChatMessage('[MHelper] ' .. u8('\xCE\xE1\xED\xEE\xE2\xEB\xE5\xED\xE8\xE5\x20\xE7\xE0\xE3\xF0\xF3\xE6\xE5\xED\xEE\x2E\x20\xCF\xE5\xF0\xE5\xE7\xE0\xE3\xF0\xF3\xE7\xEA\xE0...'), 0x66FF66)
            wait(800)
            thisScript():reload()
        else
            sampAddChatMessage('[MHelper] ' .. u8('\xCE\xF8\xE8\xE1\xEA\xE0\x20\xE7\xE0\xE3\xF0\xF3\xE7\xEA\xE8\x20\xEE\xE1\xED\xEE\xE2\xEB\xE5\xED\xE8\xFF'), 0xFF6666)
        end
    end)
end


local LOGO_PATH = RESOURCE_DIR .. '\\mlogo.png'
local OLD_LOGO_PATH = 'D:\\Downloads\\mlogo.png'

local defaults = {
    main = {
        language = 'ru',
        logo_path = LOGO_PATH,
        auto_text = false,
        auto_leader = false,
        auto_mask = false,
        heal_bind = true,
        heal_key = vkeys.VK_H,
        auto_text_delay = 2500,
        mask_delay = 1500,
        helper_network = false,
        spawn_bind = false,
        spawn_key = vkeys.VK_F2,
        spawn_car_id = 411
    },
    text = {
        auto_text_value = ''
    }
}

local cfg = inicfg.load(defaults, CONFIG_NAME)
if cfg == nil then
    cfg = defaults
end
cfg.main = cfg.main or {}
cfg.text = cfg.text or {}
for key, value in pairs(defaults.main) do
    if cfg.main[key] == nil then
        cfg.main[key] = value
    end
end
for key, value in pairs(defaults.text) do
    if cfg.text[key] == nil then
        cfg.text[key] = value
    end
end

local menu = imgui.ImBool(false)
local langIndex = imgui.ImInt((cfg.main.language or 'ru') == 'en' and 0 or 1)
local autoTextState = imgui.ImBool(cfg.main.auto_text)
local autoLeaderState = imgui.ImBool(cfg.main.auto_leader)
local autoMaskState = imgui.ImBool(cfg.main.auto_mask)
local healBindState = imgui.ImBool(cfg.main.heal_bind)
local helperNetworkState = imgui.ImBool(cfg.main.helper_network)
local spawnBindState = imgui.ImBool(cfg.main.spawn_bind)
local spawnCarIdState = imgui.ImInt(tonumber(cfg.main.spawn_car_id) or 411)
local autoTextBuffer = imgui.ImBuffer(u8(cfg.text.auto_text_value or ''), 256)
local logoTexture = nil
local styleApplied = false
local fontLoaded = false
local captureHealKey = false
local captureSpawnKey = false
local captureStartedAt = 0
local autoTextSent = false
local pendingAutoTextDialog = false
local pendingAutoTextStartedAt = 0
local lastMaskAt = 0
local leaderPromptAt = 0
local helperAnnounced = false

local MH_JOIN_MARKER = '[MHJOIN]'
local MH_CHAT_MARKER = '[MHMC]'

local LANG = {
    en = {
        players_team = 'Players Team',
        system = 'System',
        title = 'Monser Helper',
        subtitle = 'Tools for Monser DM players',
        language = 'Language',
        auto_text = 'Auto text /text',
        after_join = 'after join',
        text_above = 'Text above head',
        auto_leader = 'Auto leader accept',
        auto_leader_hint = 'presses Y on leader offer',
        auto_mask = 'Auto mask after death',
        auto_mask_hint = '/mask after death',
        medkit_bind = 'Medkit bind',
        medkit_hint = '/healme by key',
        current_key = 'Current key',
        press_key = 'Press a key... Esc to cancel',
        change_medkit = 'Change medkit key',
        short_commands = 'Short commands',
        examples = 'Examples',
        save_settings = 'Save settings',
        reload_script = 'Reload script',
        tip = 'Tip: /mh opens and closes the menu.',
        settings_saved = 'Settings saved.',
        medkit_key = 'Medkit key',
        loaded = 'Loaded. Menu: /mh or /mhelper.',
        logo_missing = 'Logo not found',
        enabled = 'Enabled',
        disabled = 'Disabled',
        commands = 'Commands',
        features = 'Features',
        connect = 'Quick commands',
        status = 'Status',
        brand = 'Monser DM assistant',
        help_auto_text = 'After joining, opens /text and fills this text into the dialog.',
        help_auto_leader = 'Presses Y when the server offers you gang leadership.',
        help_auto_mask = 'Sends /mask after your death.',
        help_medkit = 'Sends /healme when you press the selected key.',
        help_commands = 'Short commands forward all arguments to the full command.',
        help_st = 'Sends /settp with the same arguments.',
        help_dmg = 'Sends /seans with the same arguments.',
        help_gkd = 'Sends /infcapt with the same arguments.',
        about = 'About',
        about_title = 'About Monser Helper',
        about_body = 'Monser Helper is made specifically for the Monser DM project. Features: short commands, auto text, auto leader accept, auto mask, medkit bind, /mc local tool chat. Developer: exfil. Telegram channel: t.me/logovochidori',
        close = 'Close',
        network = 'Monser Helper Network',
        network_hint = 'Experimental: sends service markers into normal chat so other tool users can see joins and /mc messages.',
        dialog_debug = 'Dialog ID log',
        dialog_debug_hint = 'Shows ID and title of every opened dialog in chat so auto text can be configured.',
        tool_chat = 'Tool local chat',
        connected_using = 'connected to the server using Monser Helper',
        local_chat_empty = 'Use: /mc text',
        dialog_line = 'Dialog',
        title_word = 'Title',
        text_dialog_id = '/text dialog ID',
        help_text_dialog_id = 'If auto text does not catch the window, enter its dialog ID from the log. -1 = auto detect.'
    },
    ru = {
        players_team = '\x50\x6C\x61\x79\x65\x72\x73\x20\x54\x65\x61\x6D',
        system = '\xD1\xE8\xF1\xF2\xE5\xEC\xE0',
        title = '\x4D\x6F\x6E\x73\x65\x72\x20\x48\x65\x6C\x70\x65\x72',
        subtitle = '\x54\x6F\x6F\x6C\x73\x20\x66\x6F\x72\x20\x4D\x6F\x6E\x73\x65\x72\x20\x44\x4D\x20\x70\x6C\x61\x79\x65\x72\x73',
        language = '\xDF\xE7\xFB\xEA',
        auto_text = '\xC0\xE2\xF2\xEE\xF2\xE5\xEA\xF1\xF2\x20\x2F\x74\x65\x78\x74',
        after_join = '\xEF\xEE\xF1\xEB\xE5\x20\xE2\xF5\xEE\xE4\xE0',
        text_above = '\xD2\xE5\xEA\xF1\xF2\x20\xED\xE0\xE4\x20\xE3\xEE\xEB\xEE\xE2\xEE\xE9',
        auto_leader = '\xC0\xE2\xF2\xEE\xEB\xE8\xE4\xE5\xF0\xEA\xE0',
        auto_leader_hint = '\xED\xE0\xE6\xE8\xEC\xE0\xE5\xF2\x20\x59\x20\xEF\xF0\xE8\x20\xEF\xF0\xE5\xE4\xEB\xEE\xE6\xE5\xED\xE8\xE8\x20\xEB\xE8\xE4\xE5\xF0\xEA\xE8',
        auto_mask = '\xC0\xE2\xF2\xEE\xEC\xE0\xF1\xEA\xE0\x20\xEF\xEE\xF1\xEB\xE5\x20\xF1\xEC\xE5\xF0\xF2\xE8',
        auto_mask_hint = '\x2F\x6D\x61\x73\x6B\x20\xEF\xEE\xF1\xEB\xE5\x20\xF1\xEC\xE5\xF0\xF2\xE8',
        medkit_bind = '\xC1\xE8\xED\xE4\x20\xE0\xEF\xF2\xE5\xF7\xEA\xE8',
        medkit_hint = '\x2F\x68\x65\x61\x6C\x6D\x65\x20\xEF\xEE\x20\xEA\xEB\xE0\xE2\xE8\xF8\xE5',
        current_key = '\xD2\xE5\xEA\xF3\xF9\xE0\xFF\x20\xEA\xEB\xE0\xE2\xE8\xF8\xE0',
        press_key = '\xCD\xE0\xE6\xEC\xE8\x20\xEA\xEB\xE0\xE2\xE8\xF8\xF3\x2E\x2E\x2E\x20\x45\x73\x63\x20\xEE\xF2\xEC\xE5\xED\xE0',
        change_medkit = '\xC8\xE7\xEC\xE5\xED\xE8\xF2\xFC\x20\xEA\xEB\xE0\xE2\xE8\xF8\xF3',
        short_commands = '\xD1\xEE\xEA\xF0\xE0\xF9\xE5\xED\xED\xFB\xE5\x20\xEA\xEE\xEC\xE0\xED\xE4\xFB',
        examples = '\xCF\xF0\xE8\xEC\xE5\xF0\xFB',
        save_settings = '\xD1\xEE\xF5\xF0\xE0\xED\xE8\xF2\xFC\x20\xED\xE0\xF1\xF2\xF0\xEE\xE9\xEA\xE8',
        reload_script = '\xCF\xE5\xF0\xE5\xE7\xE0\xE3\xF0\xF3\xE7\xE8\xF2\xFC\x20\xF1\xEA\xF0\xE8\xEF\xF2',
        tip = '\xCF\xEE\xE4\xF1\xEA\xE0\xE7\xEA\xE0\x3A\x20\x2F\x6D\x68\x20\xEE\xF2\xEA\xF0\xFB\xE2\xE0\xE5\xF2\x20\xE8\x20\xE7\xE0\xEA\xF0\xFB\xE2\xE0\xE5\xF2\x20\xEC\xE5\xED\xFE\x2E',
        settings_saved = '\xCD\xE0\xF1\xF2\xF0\xEE\xE9\xEA\xE8\x20\xF1\xEE\xF5\xF0\xE0\xED\xE5\xED\xFB\x2E',
        medkit_key = '\xCA\xEB\xE0\xE2\xE8\xF8\xE0\x20\xE0\xEF\xF2\xE5\xF7\xEA\xE8',
        loaded = '\xC7\xE0\xE3\xF0\xF3\xE6\xE5\xED\x2E\x20\xCC\xE5\xED\xFE\x3A\x20\x2F\x6D\x68\x20\xE8\xEB\xE8\x20\x2F\x6D\x68\x65\x6C\x70\x65\x72\x2E',
        logo_missing = '\xCB\xEE\xE3\xEE\xF2\xE8\xEF\x20\xED\xE5\x20\xED\xE0\xE9\xE4\xE5\xED',
        enabled = '\xC2\xEA\xEB\xFE\xF7\xE5\xED\xEE',
        disabled = '\xC2\xFB\xEA\xEB\xFE\xF7\xE5\xED\xEE',
        commands = '\xCA\xEE\xEC\xE0\xED\xE4\xFB',
        features = '\xD4\xF3\xED\xEA\xF6\xE8\xE8',
        connect = '\xC1\xFB\xF1\xF2\xF0\xFB\xE5\x20\xEA\xEE\xEC\xE0\xED\xE4\xFB',
        status = '\xD1\xF2\xE0\xF2\xF3\xF1',
        brand = '\xCF\xEE\xEC\xEE\xF9\xED\xE8\xEA\x20\x4D\x6F\x6E\x73\x65\x72\x20\x44\x4D',
        help_auto_text = '\xCF\xEE\xF1\xEB\xE5\x20\xE2\xF5\xEE\xE4\xE0\x20\xF1\xEA\xF0\xE8\xEF\xF2\x20\xEE\xF2\xEA\xF0\xEE\xE5\xF2\x20\x2F\x74\x65\x78\x74\x20\xE8\x20\xE2\xEF\xE8\xF8\xE5\xF2\x20\xF2\xE5\xEA\xF1\xF2\x20\xE8\xE7\x20\xEF\xEE\xEB\xFF\x2E',
        help_auto_leader = '\xC0\xE2\xF2\xEE\xEC\xE0\xF2\xE8\xF7\xE5\xF1\xEA\xE8\x20\xED\xE0\xE6\xE8\xEC\xE0\xE5\xF2\x20\x59\x2C\x20\xEA\xEE\xE3\xE4\xE0\x20\xF1\xE5\xF0\xE2\xE5\xF0\x20\xEF\xF0\xE5\xE4\xEB\xE0\xE3\xE0\xE5\xF2\x20\xF1\xF2\xE0\xF2\xFC\x20\xEB\xE8\xE4\xE5\xF0\xEE\xEC\x20\xE1\xE0\xED\xE4\xFB\x2E',
        help_auto_mask = '\xCF\xEE\xF1\xEB\xE5\x20\xF1\xEC\xE5\xF0\xF2\xE8\x20\xEE\xF2\xEF\xF0\xE0\xE2\xEB\xFF\xE5\xF2\x20\x2F\x6D\x61\x73\x6B\x2E',
        help_medkit = '\xCF\xEE\x20\xE2\xFB\xE1\xF0\xE0\xED\xED\xEE\xE9\x20\xEA\xEB\xE0\xE2\xE8\xF8\xE5\x20\xEE\xF2\xEF\xF0\xE0\xE2\xEB\xFF\xE5\xF2\x20\x2F\x68\x65\x61\x6C\x6D\x65\x2E',
        help_commands = '\xCA\xEE\xF0\xEE\xF2\xEA\xE8\xE5\x20\xEA\xEE\xEC\xE0\xED\xE4\xFB\x20\xEF\xE5\xF0\xE5\xF1\xFB\xEB\xE0\xFE\xF2\x20\xE0\xF0\xE3\xF3\xEC\xE5\xED\xF2\xFB\x20\xE2\x20\xEF\xEE\xEB\xED\xF3\xFE\x20\xEA\xEE\xEC\xE0\xED\xE4\xF3\x2E',
        help_st = '\xCE\xF2\xEF\xF0\xE0\xE2\xEB\xFF\xE5\xF2\x20\x2F\x73\x65\x74\x74\x70\x20\xF1\x20\xF2\xE5\xEC\xE8\x20\xE6\xE5\x20\xE0\xF0\xE3\xF3\xEC\xE5\xED\xF2\xE0\xEC\xE8\x2E',
        help_dmg = '\xCE\xF2\xEF\xF0\xE0\xE2\xEB\xFF\xE5\xF2\x20\x2F\x73\x65\x61\x6E\x73\x20\xF1\x20\xF2\xE5\xEC\xE8\x20\xE6\xE5\x20\xE0\xF0\xE3\xF3\xEC\xE5\xED\xF2\xE0\xEC\xE8\x2E',
        help_gkd = '\xCE\xF2\xEF\xF0\xE0\xE2\xEB\xFF\xE5\xF2\x20\x2F\x69\x6E\x66\x63\x61\x70\x74\x20\xF1\x20\xF2\xE5\xEC\xE8\x20\xE6\xE5\x20\xE0\xF0\xE3\xF3\xEC\xE5\xED\xF2\xE0\xEC\xE8\x2E',
        about = '\xCE\x20\xF1\xEA\xF0\xE8\xEF\xF2\xE5',
        about_title = '\xCE\x20\x4D\x6F\x6E\x73\x65\x72\x20\x48\x65\x6C\x70\x65\x72',
        about_body = '\x4D\x6F\x6E\x73\x65\x72\x20\x48\x65\x6C\x70\x65\x72\x20\xF1\xE4\xE5\xEB\xE0\xED\x20\xF1\xEF\xE5\xF6\xE8\xE0\xEB\xFC\xED\xEE\x20\xE4\xEB\xFF\x20\xEF\xF0\xEE\xE5\xEA\xF2\xE0\x20\x4D\x6F\x6E\x73\x65\x72\x20\x44\x4D\x2E\x20\xC2\xEE\xE7\xEC\xEE\xE6\xED\xEE\xF1\xF2\xE8\x3A\x20\xF1\xEE\xEA\xF0\xE0\xF9\xE5\xED\xED\xFB\xE5\x20\xEA\xEE\xEC\xE0\xED\xE4\xFB\x2C\x20\xE0\xE2\xF2\xEE\xF2\xE5\xEA\xF1\xF2\x2C\x20\xE0\xE2\xF2\xEE\xEB\xE8\xE4\xE5\xF0\xEA\xE0\x2C\x20\xE0\xE2\xF2\xEE\xEC\xE0\xF1\xEA\xE0\x2C\x20\xE1\xE8\xED\xE4\x20\xE0\xEF\xF2\xE5\xF7\xEA\xE8\x2C\x20\xEB\xEE\xEA\xE0\xEB\xFC\xED\xFB\xE9\x20\xF7\xE0\xF2\x20\x2F\x6D\x63\x20\xEC\xE5\xE6\xE4\xF3\x20\xE8\xE3\xF0\xEE\xEA\xE0\xEC\xE8\x20\xF1\x20\xF2\xF3\xEB\xF1\xEE\xEC\x2E\x20\xD0\xE0\xE7\xF0\xE0\xE1\xEE\xF2\xF7\xE8\xEA\x3A\x20\x65\x78\x66\x69\x6C\x2E\x20\x54\x65\xEB\xE5\xE3\xF0\xE0\xEC\x20\xEA\xE0\xED\xE0\xEB\x20\xF0\xE0\xE7\xF0\xE0\xE1\xEE\xF2\xF7\xE8\xEA\xE0\x3A\x20\x74\x2E\x6D\x65\x2F\x6C\x6F\x67\x6F\x76\x6F\x63\x68\x69\x64\x6F\x72\x69',
        close = '\xC7\xE0\xEA\xF0\xFB\xF2\xFC',
        network = '\x4D\x6F\x6E\x73\x65\x72\x20\x48\x65\x6C\x70\x65\x72\x20\x4E\x65\x74\x77\x6F\x72\x6B',
        network_hint = '\xDD\xEA\xF1\xEF\xE5\xF0\xE8\xEC\xE5\xED\xF2\xE0\xEB\xFC\xED\xEE\x3A\x20\xEE\xF2\xEF\xF0\xE0\xE2\xEB\xFF\xE5\xF2\x20\xF1\xEB\xF3\xE6\xE5\xE1\xED\xFB\xE5\x20\xEC\xE0\xF0\xEA\xE5\xF0\xFB\x20\xE2\x20\xEE\xE1\xFB\xF7\xED\xFB\xE9\x20\xF7\xE0\xF2\x2C\x20\xF7\xF2\xEE\xE1\xFB\x20\xE4\xF0\xF3\xE3\xE8\xE5\x20\xEF\xEE\xEB\xFC\xE7\xEE\xE2\xE0\xF2\xE5\xEB\xE8\x20\xF2\xF3\xEB\xF1\xE0\x20\xE2\xE8\xE4\xE5\xEB\xE8\x20\xEF\xEE\xE4\xEA\xEB\xFE\xF7\xE5\xED\xE8\xE5\x20\xE8\x20\x2F\x6D\x63\x2E',
        dialog_debug = '\xCB\xEE\xE3\x20\x49\x44\x20\xE4\xE8\xE0\xEB\xEE\xE3\xEE\xE2',
        dialog_debug_hint = '\xCF\xEE\xEA\xE0\xE7\xFB\xE2\xE0\xE5\xF2\x20\xE2\x20\xF7\xE0\xF2\xE5\x20\x49\x44\x20\xE8\x20\xE7\xE0\xE3\xEE\xEB\xEE\xE2\xEE\xEA\x20\xEA\xE0\xE6\xE4\xEE\xE3\xEE\x20\xEE\xF2\xEA\xF0\xFB\xF2\xEE\xE3\xEE\x20\xE4\xE8\xE0\xEB\xEE\xE3\xE0\x2C\x20\xF7\xF2\xEE\xE1\xFB\x20\xED\xE0\xF1\xF2\xF0\xEE\xE8\xF2\xFC\x20\xE0\xE2\xF2\xEE\xF2\xE5\xEA\xF1\xF2\x2E',
        tool_chat = '\xCB\xEE\xEA\xE0\xEB\xFC\xED\xFB\xE9\x20\xF7\xE0\xF2\x20\xF2\xF3\xEB\xF1\xE0',
        connected_using = '\xEF\xEE\xE4\xEA\xEB\xFE\xF7\xE8\xEB\xF1\xFF\x20\xEA\x20\xF1\xE5\xF0\xE2\xE5\xF0\xF3\x20\xE8\xF1\xEF\xEE\xEB\xFC\xE7\xF3\xFF\x20\x4D\x6F\x6E\x73\x65\x72\x20\x48\x65\x6C\x70\x65\x72',
        local_chat_empty = '\xC8\xF1\xEF\xEE\xEB\xFC\xE7\xF3\xE9\x3A\x20\x2F\x6D\x63\x20\xF2\xE5\xEA\xF1\xF2',
        dialog_line = '\xC4\xE8\xE0\xEB\xEE\xE3',
        title_word = '\xC7\xE0\xE3\xEE\xEB\xEE\xE2\xEE\xEA',
        text_dialog_id = '\x49\x44\x20\xE4\xE8\xE0\xEB\xEE\xE3\xE0\x20\x2F\x74\x65\x78\x74',
        help_text_dialog_id = '\xC5\xF1\xEB\xE8\x20\xE0\xE2\xF2\xEE\xF2\xE5\xEA\xF1\xF2\x20\xED\xE5\x20\xEB\xEE\xE2\xE8\xF2\x20\xEE\xEA\xED\xEE\x2C\x20\xE2\xEF\xE8\xF8\xE8\x20\xF1\xFE\xE4\xE0\x20\x49\x44\x20\xE4\xE8\xE0\xEB\xEE\xE3\xE0\x20\xE8\xE7\x20\xEB\xEE\xE3\xE0\x2E\x20\x2D\x31\x20\x3D\x20\xE0\xE2\xF2\xEE\xEE\xEF\xF0\xE5\xE4\xE5\xEB\xE5\xED\xE8\xE5\x2E'
    }
}

local leaderNeedles = {
    lead = '\xC2\xFB\x20\xEB\xE8\xE4\xE8\xF0\xF3\xE5\xF2\xE5',
    kills = '\xEF\xEE\x20\xF3\xE1\xE8\xE9\xF1\xF2\xE2\xE0\xEC',
    become = '\xF1\xF2\xE0\xF2\xFC\x20\xEB\xE8\xE4\xE5\xF0\xEE\xEC\x20\xE1\xE0\xED\xE4\xFB',
    yes = '\x59\x20\x2D\x20\xF1\xEE\xE3\xEB\xE0\xF1\xE8\xF2\xFC\xF1\xFF',
    no = '\x4E\x20\x2D\x20\xEE\xF2\xEA\xE0\xE7\xE0\xF2\xFC\xF1\xFF'
}

local textDialogNeedles = {
    title = '\xCD\xE0\xE4\xEF\xE8\xF1\xFC\x20\xED\xE0\xE4\x20\xE3\xEE\xEB\xEE\xE2\xEE\xE9',
    body = '\xC2\xE2\xE5\xE4\xE8\xF2\xE5\x20\xF2\xE5\xEA\xF1\xF2'
}

local function currentLanguage()
    return (cfg.main.language == 'en') and 'en' or 'ru'
end

local function lang(key)
    local language = currentLanguage()
    local value = LANG[language][key] or LANG.en[key] or key
    if language == 'ru' then
        return u8(value)
    end
    return value
end

local function chatText(key)
    local language = currentLanguage()
    return LANG[language][key] or LANG.en[key] or key
end

local function helpMarker(key)
    imgui.SameLine()
    imgui.TextDisabled('(?)')
    if imgui.IsItemHovered() then
        imgui.BeginTooltip()
        imgui.PushTextWrapPos(360)
        imgui.Text(lang(key))
        imgui.PopTextWrapPos()
        imgui.EndTooltip()
    end
end

local function ensureConfigFields()
    cfg.main = cfg.main or {}
    cfg.text = cfg.text or {}

    for key, value in pairs(defaults.main) do
        if cfg.main[key] == nil then
            cfg.main[key] = value
        end
    end

    for key, value in pairs(defaults.text) do
        if cfg.text[key] == nil then
            cfg.text[key] = value
        end
    end
end

local function saveConfig()
    cfg.main.language = langIndex.v == 0 and 'en' or 'ru'
    cfg.main.auto_text = autoTextState.v
    cfg.main.auto_leader = autoLeaderState.v
    cfg.main.auto_mask = autoMaskState.v
    cfg.main.heal_bind = healBindState.v
    cfg.main.helper_network = helperNetworkState.v
    cfg.main.spawn_bind = spawnBindState.v
    cfg.main.spawn_key = cfg.main.spawn_key
    cfg.main.spawn_car_id = spawnCarIdState.v
    cfg.text.auto_text_value = u8:decode(autoTextBuffer.v)
    inicfg.save(cfg, CONFIG_NAME)
end

local function reloadConfig()
    cfg = inicfg.load(defaults, CONFIG_NAME)
    if cfg == nil then
        cfg = defaults
    end
    ensureConfigFields()

    langIndex.v = cfg.main.language == 'en' and 0 or 1
    autoTextState.v = cfg.main.auto_text
    autoLeaderState.v = cfg.main.auto_leader
    autoMaskState.v = cfg.main.auto_mask
    healBindState.v = cfg.main.heal_bind
    helperNetworkState.v = cfg.main.helper_network
    spawnBindState.v = cfg.main.spawn_bind
    spawnCarIdState.v = tonumber(cfg.main.spawn_car_id) or 411
    autoTextBuffer.v = u8(cfg.text.auto_text_value or '')
end

local function applyMonserStyle()
    if styleApplied then
        return
    end

    imgui.SwitchContext()
    local style = imgui.GetStyle()
    local colors = style.Colors
    local clr = imgui.Col

    style.WindowPadding = imgui.ImVec2(16, 14)
    style.FramePadding = imgui.ImVec2(10, 6)
    style.ItemSpacing = imgui.ImVec2(10, 8)
    style.ItemInnerSpacing = imgui.ImVec2(8, 6)
    style.WindowRounding = 12.0
    style.ChildWindowRounding = 10.0
    style.FrameRounding = 8.0
    style.ScrollbarRounding = 10.0
    style.GrabRounding = 8.0
    style.WindowTitleAlign = imgui.ImVec2(0.5, 0.5)

    colors[clr.Text] = imgui.ImVec4(0.19, 0.13, 0.28, 1.00)
    colors[clr.TextDisabled] = imgui.ImVec4(0.45, 0.37, 0.56, 1.00)
    colors[clr.WindowBg] = imgui.ImVec4(0.96, 0.94, 1.00, 0.98)
    colors[clr.ChildWindowBg] = imgui.ImVec4(0.91, 0.87, 1.00, 0.92)
    colors[clr.PopupBg] = imgui.ImVec4(0.98, 0.96, 1.00, 0.98)
    colors[clr.Border] = imgui.ImVec4(0.61, 0.43, 0.91, 0.55)
    colors[clr.BorderShadow] = imgui.ImVec4(0.30, 0.12, 0.50, 0.00)
    colors[clr.FrameBg] = imgui.ImVec4(1.00, 1.00, 1.00, 0.92)
    colors[clr.FrameBgHovered] = imgui.ImVec4(0.88, 0.80, 1.00, 1.00)
    colors[clr.FrameBgActive] = imgui.ImVec4(0.78, 0.66, 1.00, 1.00)
    colors[clr.TitleBg] = imgui.ImVec4(0.72, 0.57, 0.95, 1.00)
    colors[clr.TitleBgActive] = imgui.ImVec4(0.55, 0.34, 0.86, 1.00)
    colors[clr.CheckMark] = imgui.ImVec4(0.49, 0.23, 0.86, 1.00)
    colors[clr.SliderGrab] = imgui.ImVec4(0.54, 0.31, 0.88, 1.00)
    colors[clr.SliderGrabActive] = imgui.ImVec4(0.38, 0.12, 0.75, 1.00)
    colors[clr.Button] = imgui.ImVec4(0.75, 0.62, 0.98, 1.00)
    colors[clr.ButtonHovered] = imgui.ImVec4(0.64, 0.46, 0.96, 1.00)
    colors[clr.ButtonActive] = imgui.ImVec4(0.48, 0.25, 0.87, 1.00)
    colors[clr.Header] = imgui.ImVec4(0.78, 0.68, 1.00, 0.85)
    colors[clr.HeaderHovered] = imgui.ImVec4(0.68, 0.51, 0.98, 0.95)
    colors[clr.HeaderActive] = imgui.ImVec4(0.55, 0.34, 0.88, 1.00)
    colors[clr.ScrollbarBg] = imgui.ImVec4(0.88, 0.82, 0.98, 0.65)
    colors[clr.ScrollbarGrab] = imgui.ImVec4(0.68, 0.50, 0.93, 0.90)
    colors[clr.ScrollbarGrabHovered] = imgui.ImVec4(0.58, 0.38, 0.89, 1.00)
    colors[clr.ScrollbarGrabActive] = imgui.ImVec4(0.48, 0.25, 0.82, 1.00)
    colors[clr.TextSelectedBg] = imgui.ImVec4(0.68, 0.49, 0.96, 0.40)

    styleApplied = true
end

local function loadLogo()
    if logoTexture ~= nil then
        return
    end

    if not doesDirectoryExist(RESOURCE_DIR) then
        createDirectory(RESOURCE_DIR)
    end

    if not doesFileExist(LOGO_PATH) and doesFileExist(OLD_LOGO_PATH) then
        local source = io.open(OLD_LOGO_PATH, 'rb')
        local target = io.open(LOGO_PATH, 'wb')
        if source ~= nil and target ~= nil then
            target:write(source:read('*a'))
        end
        if source ~= nil then source:close() end
        if target ~= nil then target:close() end
    end

    local path = cfg.main.logo_path or defaults.main.logo_path
    if path == OLD_LOGO_PATH or path == '' or not doesFileExist(path) then
        path = LOGO_PATH
        cfg.main.logo_path = path
        inicfg.save(cfg, CONFIG_NAME)
    end

    if doesFileExist(path) then
        local ok, texture = pcall(imgui.CreateTextureFromFile, path)
        if ok then
            logoTexture = texture
        end
    end
end

function imgui.BeforeDrawFrame()
    if not fontLoaded then
        local glyphRanges = imgui.GetIO().Fonts:GetGlyphRangesCyrillic()
        imgui.GetIO().Fonts:Clear()
        imgui.GetIO().Fonts:AddFontFromFileTTF(getFolderPath(0x14) .. '\\arialbd.ttf', 15, nil, glyphRanges)
        imgui.RebuildFonts()
        fontLoaded = true
    end

    applyMonserStyle()
    loadLogo()
end

local function sendCommand(command, args)
    args = args or ''
    if #args > 0 then
        sampSendChat(command .. ' ' .. args)
    else
        sampSendChat(command)
    end
end

local function getKeyName(vkey)
    return vkeys.id_to_name(vkey) or ('VK ' .. tostring(vkey))
end

local function canUseHotkeys()
    if menu.v or captureHealKey or captureSpawnKey then
        return false
    end
    if sampIsChatInputActive and sampIsChatInputActive() then
        return false
    end
    if sampIsDialogActive and sampIsDialogActive() then
        return false
    end
    return true
end

local function pressVirtualKey(vkey)
    lua_thread.create(function()
        ffi.C.keybd_event(vkey, 0, 0, 0)
        wait(80)
        ffi.C.keybd_event(vkey, 0, KEYEVENTF_KEYUP, 0)
    end)
end

local function runAutoText()
    if autoTextSent or not cfg.main.auto_text then
        return
    end

    local text = cfg.text.auto_text_value or ''
    if #text == 0 then
        return
    end

    autoTextSent = true
    lua_thread.create(function()
        wait(cfg.main.auto_text_delay)
        if isSampAvailable() then
            pendingAutoTextDialog = true
            pendingAutoTextStartedAt = os.clock() * 1000
            sampSendChat('/text')
        end
    end)
end

local function runAutoMask()
    if not cfg.main.auto_mask then
        return
    end

    local now = os.clock() * 1000
    if now - lastMaskAt < 2500 then
        return
    end

    lastMaskAt = now
    lua_thread.create(function()
        wait(cfg.main.mask_delay)
        if isSampAvailable() then
            sampSendChat('/mask')
        end
    end)
end

local function stripColors(text)
    return (text or ''):gsub('{%x%x%x%x%x%x}', '')
end

local function shortText(text, limit)
    text = stripColors(text or '')
    limit = limit or 80
    if #text > limit then
        return text:sub(1, limit) .. '...'
    end
    return text
end

local function getPlayerNickname(playerId)
    local ok, nickname = pcall(sampGetPlayerNickname, playerId)
    if ok and nickname ~= nil and #tostring(nickname) > 0 then
        return nickname
    end
    return 'ID ' .. tostring(playerId)
end

local function getMyPlayerId()
    local ok, playerId = sampGetPlayerIdByCharHandle(PLAYER_PED)
    if ok then
        return playerId
    end
    return -1
end

local function addMhMessage(text)
    sampAddChatMessage('[MH] {FFFFFF}' .. text, 0xDDBBFF)
end

local function sendHelperAnnounce()
    -- backend not connected, nothing to announce
    helperAnnounced = true
end

local function isLeaderOffer(text)
    text = stripColors(text)
    local hasLeadLine = text:find(leaderNeedles.lead, 1, true)
        and text:find(leaderNeedles.kills, 1, true)
        and text:find(leaderNeedles.become, 1, true)
    local hasChoiceLine = text:find(leaderNeedles.yes, 1, true)
        and text:find(leaderNeedles.no, 1, true)

    if hasLeadLine then
        leaderPromptAt = os.clock() * 1000
    end

    return hasChoiceLine and (hasLeadLine or os.clock() * 1000 - leaderPromptAt < 5000)
end

local function languageButton(label, index)
    local active = langIndex.v == index
    if active then
        imgui.PushStyleColor(imgui.Col.Button, imgui.ImVec4(0.48, 0.25, 0.87, 1.00))
        imgui.PushStyleColor(imgui.Col.ButtonHovered, imgui.ImVec4(0.48, 0.25, 0.87, 1.00))
        imgui.PushStyleColor(imgui.Col.Text, imgui.ImVec4(1.00, 1.00, 1.00, 1.00))
    end

    if imgui.Button(label, imgui.ImVec2(92, 28)) then
        langIndex.v = index
        saveConfig()
    end

    if active then
        imgui.PopStyleColor(3)
    end
end

local function drawSidebar()
    -- sidebar removed
end

local function drawHeader()
    imgui.BeginChild('brand_header', imgui.ImVec2(0, 86), true)
    imgui.BeginGroup()
    imgui.TextColored(imgui.ImVec4(0.40, 0.14, 0.78, 1.00), lang('title'))
    imgui.TextDisabled(lang('brand'))
    imgui.TextDisabled('/mh  |  /mhelper')
    imgui.EndGroup()
    imgui.SameLine(610)
    imgui.BeginGroup()
    imgui.Text(lang('language'))
    languageButton('English', 0)
    imgui.SameLine()
    languageButton(u8('\xD0\xF3\xF1\xF1\xEA\xE8\xE9'), 1)
    imgui.EndGroup()
    imgui.EndChild()
    imgui.Separator()
end

local function drawFeaturePanel()
    imgui.BeginChild('features', imgui.ImVec2(405, 400), true)
    imgui.TextColored(imgui.ImVec4(0.42, 0.17, 0.80, 1.00), lang('features'))
    imgui.Separator()

    if imgui.Checkbox(lang('auto_text'), autoTextState) then
        saveConfig()
    end
    helpMarker('help_auto_text')
    imgui.PushItemWidth(250)
    if imgui.InputText('##auto_text_value', autoTextBuffer) then
        saveConfig()
    end
    imgui.PopItemWidth()
    imgui.SameLine()
    imgui.TextDisabled(lang('text_above'))

    imgui.Spacing()
    if imgui.Checkbox(lang('auto_leader'), autoLeaderState) then
        saveConfig()
    end
    helpMarker('help_auto_leader')

    if imgui.Checkbox(lang('auto_mask'), autoMaskState) then
        saveConfig()
    end
    helpMarker('help_auto_mask')

    imgui.Spacing()
    if imgui.Checkbox(lang('medkit_bind'), healBindState) then
        saveConfig()
    end
    helpMarker('help_medkit')
    imgui.Text(lang('current_key') .. ': ' .. getKeyName(cfg.main.heal_key))
    if captureHealKey then
        imgui.TextColored(imgui.ImVec4(0.56, 0.24, 0.90, 1.00), lang('press_key'))
    elseif imgui.Button(lang('change_medkit') .. '##heal', imgui.ImVec2(190, 28)) then
        captureHealKey = true
        captureSpawnKey = false
        captureStartedAt = os.clock() * 1000
    end

    imgui.Spacing()
    imgui.Separator()

    -- Spawn bind
    if imgui.Checkbox(u8('\xC0\xE2\xF2\xEE\xF1\xEF\xE0\xE2\xED\x20\xEC\xE0\xF8\xE8\xED\xFB'), spawnBindState) then
        saveConfig()
    end
    imgui.SameLine()
    imgui.TextDisabled('(?)')
    if imgui.IsItemHovered() then
        imgui.BeginTooltip()
        imgui.Text(u8('\x2F\x76\x65\x68\x20\x3C\x49\x44\x3E\x20\x31\x20\x31\x20\xEF\xEE\x20\xEA\xEB\xE0\xE2\xE8\xF8\xE5'))
        imgui.EndTooltip()
    end

    imgui.PushItemWidth(100)
    if imgui.InputInt(u8('\x49\x44\x20\xEC\xE0\xF8\xE8\xED\xFB'), spawnCarIdState) then
        if spawnCarIdState.v < 400 then spawnCarIdState.v = 400 end
        if spawnCarIdState.v > 611 then spawnCarIdState.v = 611 end
        saveConfig()
    end
    imgui.PopItemWidth()

    imgui.Text(u8('\xCA\xEB\xE0\xE2\xE8\xF8\xE0\x20\xF1\xEF\xE0\xE2\xED\xE0\x3A\x20') .. getKeyName(cfg.main.spawn_key))
    if captureSpawnKey then
        imgui.TextColored(imgui.ImVec4(0.56, 0.24, 0.90, 1.00), lang('press_key'))
    elseif imgui.Button(u8('\xC8\xE7\xEC\xE5\xED\xE8\xF2\xFC\x20\xEA\xEB\xE0\xE2\xE8\xF8\xF3\x20\xF1\xEF\xE0\xE2\xED\xE0') .. '##spawn', imgui.ImVec2(190, 28)) then
        captureSpawnKey = true
        captureHealKey = false
        captureStartedAt = os.clock() * 1000
    end

    imgui.EndChild()
end

local function drawCommandPanel()
    imgui.BeginChild('commands', imgui.ImVec2(405, 380), true)
    imgui.TextColored(imgui.ImVec4(0.42, 0.17, 0.80, 1.00), lang('short_commands'))
    helpMarker('help_commands')
    imgui.Separator()
    imgui.Text('/st   -> /settp')
    helpMarker('help_st')
    imgui.Text('/dmg  -> /seans')
    helpMarker('help_dmg')
    imgui.Text('/gkd  -> /infcapt')
    helpMarker('help_gkd')

    imgui.Spacing()
    imgui.TextColored(imgui.ImVec4(0.42, 0.17, 0.80, 1.00), lang('examples'))
    imgui.Separator()
    imgui.Text('/st 10')
    imgui.Text('/dmg')
    imgui.Text('/gkd')

    imgui.Spacing()
    imgui.Separator()
    imgui.TextColored(imgui.ImVec4(0.42, 0.17, 0.80, 1.00), lang('network'))
    helpMarker('network_hint')
    imgui.TextDisabled('/mc ' .. lang('tool_chat') .. ' | backend offline')

    imgui.Spacing()
    if imgui.Button(lang('save_settings'), imgui.ImVec2(175, 30)) then
        saveConfig()
        sampAddChatMessage('[MHelper] ' .. chatText('settings_saved'), 0xB78CFF)
    end
    imgui.SameLine()
    if imgui.Button(lang('reload_script'), imgui.ImVec2(175, 30)) then
        saveConfig()
        thisScript():reload()
    end

    imgui.Spacing()
    imgui.Separator()

    -- info-блок
    imgui.PushStyleColor(imgui.Col.ChildWindowBg, imgui.ImVec4(0.52, 0.28, 0.85, 0.12))
    imgui.BeginChild('about_inline', imgui.ImVec2(360, 52), false)
    imgui.Dummy(imgui.ImVec2(0, 4))
    imgui.SetCursorPosX(10)
    imgui.TextColored(imgui.ImVec4(0.42, 0.17, 0.80, 1.00), 'Monser Helper')
    imgui.SameLine()
    imgui.TextDisabled('v1.3  by exfil  |  t.me/logovochidori')
    imgui.EndChild()
    imgui.PopStyleColor()

    imgui.Spacing()
    imgui.TextDisabled(lang('tip'))
    imgui.EndChild()
end

function imgui.OnDrawFrame()
    if not menu.v then
        return
    end

    local sw, sh = getScreenResolution()
    imgui.SetNextWindowSize(imgui.ImVec2(860, 520), imgui.Cond.Always)
    imgui.SetNextWindowPos(imgui.ImVec2((sw - 860) / 2, (sh - 520) / 2), imgui.Cond.Appearing)
    imgui.Begin(lang('title'), menu, imgui.WindowFlags.NoCollapse)
    drawHeader()
    drawFeaturePanel()
    imgui.SameLine()
    drawCommandPanel()
    imgui.End()
end

function sampev.onInitGame()
    autoTextSent = false
    helperAnnounced = false
    runAutoText()
end

function sampev.onSendSpawn()
    runAutoText()
end

function sampev.onShowDialog(dialogId, style, title, button1, button2, text)
    if not pendingAutoTextDialog then
        return
    end

    title = stripColors(title or '')
    text = stripColors(text or '')

    local isTextDialog = title:find(textDialogNeedles.title, 1, true)
        or text:find(textDialogNeedles.body, 1, true)

    if not isTextDialog then
        return
    end

    pendingAutoTextDialog = false
    local value = cfg.text.auto_text_value or ''
    lua_thread.create(function()
        wait(150)
        if #value > 0 then
            sampSendDialogResponse(dialogId, 1, 0, value)
            wait(50)
            if sampIsDialogActive and sampIsDialogActive() then
                sampCloseCurrentDialogWithButton(1)
            end
        end
    end)
end

function sampev.onServerMessage(color, text)
    if cfg.main.auto_leader and isLeaderOffer(text) then
        pressVirtualKey(VK_Y)
        sampAddChatMessage('[MHelper] Auto leader: Y.', 0xB78CFF)
    end
end

function sampev.onChatMessage(playerId, text)
    if not cfg.main.helper_network then
        return
    end

    local myId = getMyPlayerId()
    if text == MH_JOIN_MARKER then
        if playerId ~= myId then
            addMhMessage('"' .. getPlayerNickname(playerId) .. '" ' .. chatText('connected_using'))
        end
        return false
    end

    local marker = MH_CHAT_MARKER .. ' '
    if text:sub(1, #marker) == marker then
        local nickname = getPlayerNickname(playerId)
        local message = text:sub(#marker + 1)
        sampAddChatMessage('[MC] {DDBBFF}' .. nickname .. ': {FFFFFF}' .. message, 0xDDBBFF)
        return false
    end
end

function sampev.onPlayerDeathNotification(killerId, killedId, reason)
    local ok, myId = sampGetPlayerIdByCharHandle(PLAYER_PED)
    if ok and killedId == myId then
        runAutoMask()
    end
end

function sampev.onSendDeathNotification(reason, killerId)
    runAutoMask()
end

function onScriptTerminate(script, quitGame)
    if script == thisScript() and logoTexture ~= nil then
        pcall(imgui.ReleaseTexture, logoTexture)
        logoTexture = nil
    end
end

local function handleKeyCapture()
    if not captureHealKey and not captureSpawnKey then
        return
    end

    if os.clock() * 1000 - captureStartedAt < 300 then
        return
    end

    if isKeyJustPressed(vkeys.VK_ESCAPE) then
        captureHealKey = false
        captureSpawnKey = false
        return
    end

    for vk = 3, 254 do
        if vk ~= vkeys.VK_ESCAPE and vk ~= vkeys.VK_MBUTTON and isKeyJustPressed(vk) then
            if captureHealKey then
                cfg.main.heal_key = vk
                captureHealKey = false
                saveConfig()
                sampAddChatMessage('[MHelper] ' .. chatText('medkit_key') .. ': ' .. getKeyName(vk), 0xB78CFF)
            elseif captureSpawnKey then
                cfg.main.spawn_key = vk
                captureSpawnKey = false
                saveConfig()
                sampAddChatMessage('[MHelper] ' .. u8('\xCA\xEB\xE0\xE2\xE8\xF8\xE0\x20\xF1\xEF\xE0\xE2\xED\xE0') .. ': ' .. getKeyName(vk), 0xB78CFF)
            end
            return
        end
    end
end

local function handleHealBind()
    if cfg.main.heal_bind and canUseHotkeys() and isKeyJustPressed(cfg.main.heal_key) then
        sampSendChat('/healme')
    end
end

local function handleSpawnBind()
    if cfg.main.spawn_bind and canUseHotkeys() and isKeyJustPressed(cfg.main.spawn_key) then
        local id = tonumber(cfg.main.spawn_car_id) or 411
        sampSendChat('/veh ' .. id .. ' 1 1')
    end
end

function main()
    if not doesFileExist('moonloader/config/' .. CONFIG_NAME .. '.ini') then
        saveConfig()
    end

    while not isSampAvailable() do
        wait(100)
    end

    checkForUpdates()

    sampRegisterChatCommand('mh', function()
        menu.v = not menu.v
    end)
    sampRegisterChatCommand('mhelper', function()
        menu.v = not menu.v
    end)
    sampRegisterChatCommand('st', function(args)
        sendCommand('/settp', args)
    end)
    sampRegisterChatCommand('dmg', function(args)
        sendCommand('/seans', args)
    end)
    sampRegisterChatCommand('gkd', function(args)
        sendCommand('/infcapt', args)
    end)
    sampRegisterChatCommand('mc', function(args)
        args = args or ''
        if #args == 0 then
            addMhMessage(chatText('local_chat_empty'))
            return
        end
        -- backend not connected: show locally only, don't send to server chat
        addMhMessage('Monser Helper Network: ' .. chatText('disabled') .. ' (backend offline)')
    end)

    applyMonserStyle()
    loadLogo()

    sampAddChatMessage('[MHelper] ' .. chatText('loaded'), 0xB78CFF)
    runAutoText()

    while true do
        wait(0)
        if pendingAutoTextDialog and os.clock() * 1000 - pendingAutoTextStartedAt > 10000 then
            pendingAutoTextDialog = false
        end
        imgui.Process = menu.v
        handleKeyCapture()
        handleHealBind()
        handleSpawnBind()
    end
end
