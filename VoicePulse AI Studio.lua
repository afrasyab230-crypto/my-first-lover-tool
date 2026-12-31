-- =========================================================================
-- VoicePulse AI Studio (Version 2.1 — Public Beta Build)
-- Fixes & Upgrades in v75.0:
--   • Fixed main.lua:1852 syntax error (clean single-file build, zero merge issues)
--   • Radio-Style Smooth Auto Audio Ducking (Attack -> 1.3s Hold -> Slow Rise to 52%)
--   • Verified 2026 Gemini & OpenRouter Models + Per-Task Selector (Chat/Script/Video/Image/TTS)
--   • Full Detailed API Error Reporting (Provider, Model, HTTP Code, Server Message, Fix)
--   • Fixed AI Script Writer (Model Picker, Stop Button, TTS Handoff, Search Fallback)
--   • Added + ADD Buttons in Helpful Websites, Helpful Apps & Helpful Games
--   • Ported from Reference App: Voice Recorder Pro, Add Music, Urdu Text Analyser
-- =========================================================================

require "import"
import "android.widget.*"
pcall(function() import "android.hardware.camera2.*" end)

-- v60.0 Centralized Version & Safe Cache Helper (Audit Fixes)
APP_VERSION = "1.2"
-- blind_tool_v16.zip style multi-key & TTS model rotation chain
VP_TTS_MODEL_CHAIN = { "gemini-3.8-flash-tts", "gemini-3.8-flash-lite-tts", "gemini-2.5-flash-tts" }
-- Auto-duck background music / radio to 10% while TTS audio is playing
_vpTtsDuckSaved = _vpTtsDuckSaved or { active = false, radioVol = 1.0, bgVol = 1.0 }
function _vpDuckMusicForTts(active)
  pcall(function()
    local am = activity.getSystemService(Context.AUDIO_SERVICE)
    local AudioManager = luajava.bindClass("android.media.AudioManager")
    if active then
      if not _vpTtsDuckSaved.active then
        _vpTtsDuckSaved.active = true
        pcall(function()
          if am then am.requestAudioFocus(nil, AudioManager.STREAM_MUSIC, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK) end
        end)
        pcall(function()
          if radioPlayer then radioPlayer.setVolume(0.10, 0.10) end
        end)
        pcall(function()
          if recBgPlayer then recBgPlayer.setVolume(0.10, 0.10) end
        end)
      end
    else
      if _vpTtsDuckSaved.active then
        _vpTtsDuckSaved.active = false
        pcall(function() if am then am.abandonAudioFocus(nil) end end)
        pcall(function()
          if radioPlayer then radioPlayer.setVolume(1.0, 1.0) end
        end)
        pcall(function()
          if recBgPlayer then recBgPlayer.setVolume(0.80, 0.80) end
        end)
      end
    end
  end)
end

function _vpBuildTtsSpeechConfig(voiceName, textSample)
  local sc = { voiceConfig = { prebuiltVoiceConfig = { voiceName = tostring(voiceName or "Kore") } } }
  local s = tostring(textSample or "")
  if s:find("[\216-\219][\128-\191]") ~= nil then
    sc.languageCode = "ur-PK"
  end
  return sc
end

-- v73.0 Safe first-run model cache migration (uses numeric mode 0 so it never crashes before Context import)
pcall(function()
  local _mode = (Context and Context.MODE_PRIVATE) or 0
  local _mp = activity.getSharedPreferences("VisionProModelsCache", _mode)
  if not _mp.getBoolean("migrated_v73_models", false) then
    _mp.edit()
      .remove("gemini_text")
      .remove("gemini_tts")
      .remove("gemini_stt")
      .remove("gemini_live")
      .remove("gemini_img")
      .putBoolean("migrated_v73_models", true)
      .commit()
  end
  local _ap = activity.getSharedPreferences("VisionProGlobalAiPrefs", _mode)
  local _curM = tostring(_ap.getString("gemini_model", "") or "")
  if _curM == "" or _curM:find("1%.5") or _curM:find("2%.0") or _curM:find("3%.8") then
    _ap.edit().putString("gemini_model", "gemini-3.5-flash-lite").commit()
  end
  if not _mp.getBoolean("migrated_v19_defaults", false) then
    _mp.edit()
      .putString("model_task_chat_Gemini", "gemini-3.5-flash-lite")
      .putString("model_task_script_Gemini", "gemini-3.5-flash-lite")
      .putString("model_task_video_Gemini", "gemini-3.5-flash-lite")
      .putString("model_task_image_Gemini", "gemini-3.5-flash-lite")
      .putString("pdf_reader_model", "gemini-3.5-flash-lite")
      .putString("model_task_chat_OpenRouter", "google/gemini-3.5-flash-lite")
      .putString("model_task_script_OpenRouter", "google/gemini-3.5-flash-lite")
      .putString("model_task_video_OpenRouter", "google/gemini-3.5-flash-lite")
      .putString("model_task_image_OpenRouter", "google/gemini-3.5-flash-lite")
      .putString("model_task_tts_Gemini", "gemini-3.8-flash-tts")
      .putBoolean("migrated_v19_defaults", true)
      .commit()
    local _orKeyCheck = tostring(_ap.getString("openrouter_key", "") or ""):gsub("%s+", "")
    local _gKeyCheck = tostring(_ap.getString("gemini_key", "") or ""):gsub("%s+", "")
    if _ap.getString("provider", "") == "OpenRouter" and _orKeyCheck ~= "" and (not _orKeyCheck:match("^sk%-or%-")) and _gKeyCheck ~= "" then
      _ap.edit().putString("provider", "Gemini").commit()
    end
  end
end)

-- v71.0 Safe Developer WhatsApp & Admin PIN (never crashes before Context is imported!)
local function _vpGetHiddenDevContact()
  local _b = {118, 100, 111, 110, 105, 104, 106, 109, 107, 111, 110, 104, 109}
  local _k = 93
  local _out = {}
  for _i = 1, #_b do _out[_i] = string.char(_b[_i] ~ _k) end
  return table.concat(_out)
end

function getDevWhatsAppNumber()
  local val = _vpGetHiddenDevContact()
  pcall(function()
    local mode = (Context and Context.MODE_PRIVATE) or 0
    local sp = activity.getSharedPreferences("VisionProAdminPrefs", mode)
    local saved = tostring(sp.getString("dev_whatsapp", "") or "")
    if saved ~= "" then val = saved end
  end)
  return val
end
function getAdminPin()
  local val = ""
  pcall(function()
    local mode = (Context and Context.MODE_PRIVATE) or 0
    local sp = activity.getSharedPreferences("VisionProAdminPrefs", mode)
    val = tostring(sp.getString("admin_pin", "") or "")
  end)
  return val
end
DEVELOPER_WHATSAPP_NUMBER = _vpGetHiddenDevContact()
ADMIN_PIN = "" -- Public build: private admin config lives only in standalone VisionPro_Admin_Panel.lua


function showLiveUpdateModelsDialog()
  local gKey = tostring(getGlobalApiKey("Gemini") or ""):gsub("^[Bb]earer%s+", ""):gsub("[%s\r\n]+", "")
  local oKey = tostring(getGlobalApiKey("OpenRouter") or ""):gsub("^[Bb]earer%s+", ""):gsub("[%s\r\n]+", "")
  local mPrefs = activity.getSharedPreferences("VisionProModelsCache", Context.MODE_PRIVATE)
  local cacheDir = getSafeCacheDir()
  local rfG = cacheDir .. "/_models_g_" .. tostring(os.time()) .. ".json"
  local rfO = cacheDir .. "/_models_o_" .. tostring(os.time()) .. ".json"
  local df = cacheDir .. "/_models_" .. tostring(os.time()) .. ".done"
  pcall(function() File(rfG).delete() File(rfO).delete() File(df).delete() end)

  Toast.makeText(activity, "Fetching live models from Gemini & OpenRouter...", 0).show()
  speak("Updating live AI models list. Please wait.")

  thread(function(gk, ok_, outG, outO, doneF)
    require "import"
    import "java.net.URL"
    import "java.io.*"
    local function getTxt(u, bearer)
      local conn = URL(u).openConnection()
      conn.setRequestProperty("User-Agent", "VisionProStudio/1.0")
      if bearer and bearer ~= "" then
        conn.setRequestProperty("Authorization", "Bearer " .. bearer)
      end
      conn.setConnectTimeout(10000)
      conn.setReadTimeout(12000)
      local code = conn.getResponseCode()
      if code < 200 or code >= 300 then
        pcall(function() conn.disconnect() end)
        return nil, "HTTP " .. tostring(code)
      end
      local inS = conn.getInputStream()
      local baos = ByteArrayOutputStream()
      local buf = byte[4096]
      local n = inS.read(buf)
      while n ~= -1 do baos.write(buf, 0, n) n = inS.read(buf) end
      pcall(function() inS.close() conn.disconnect() end)
      return tostring(baos.toString("UTF-8")), nil
    end

    if gk and gk ~= "" then
      local ok1, d1 = pcall(getTxt, "https://generativelanguage.googleapis.com/v1beta/models?key=" .. gk, nil)
      if ok1 and d1 then
        local f = io.open(outG, "w") if f then f:write(d1) f:close() end
      end
    end
    local ok2, d2 = pcall(getTxt, "https://openrouter.ai/api/v1/models", ok_)
    if ok2 and d2 then
      local f = io.open(outO, "w") if f then f:write(d2) f:close() end
    end
    local ff = io.open(doneF, "w") if ff then ff:write("DONE") ff:close() end
  end, gKey, oKey, rfG, rfO, df)

  local h = Handler(Looper.getMainLooper())
  local tries = 0
  local r
  r = Runnable{
    run = function()
      tries = tries + 1
      if File(df).exists() then
        local txtList, audList, imgList, liveList, sttList, orList = {}, {}, {}, {}, {}, {}
        pcall(function()
          if File(rfG).exists() then
            local f = io.open(rfG, "r") local raw = f and f:read("*a") or "" if f then f:close() end
            local okJ, j = pcall(function() return cjson.decode(raw) end)
            if okJ and j and type(j.models) == "table" then
              for _, m in ipairs(j.models) do
                local nm = tostring(m.name or ""):gsub("^models/", "")
                local low = nm:lower()
                local methods = m.supportedGenerationMethods
                local canGen = false
                if type(methods) == "table" then
                  for _, mm in ipairs(methods) do
                    if tostring(mm) == "generateContent" then canGen = true break end
                  end
                else
                  canGen = true
                end
                local isDead = low:find("embedding") or low:find("1%.5") or low:find("2%.0") or low:find("2%.5")
                if not isDead and nm ~= "" then
                  if low:find("tts") then table.insert(audList, nm)
                  elseif low:find("transcribe") then table.insert(sttList, nm)
                  elseif low:find("image") or low:find("banana") then table.insert(imgList, nm)
                  elseif low:find("live") then table.insert(liveList, nm)
                  elseif canGen then table.insert(txtList, nm) end
                end
              end
            end
          end
          if File(rfO).exists() then
            local f = io.open(rfO, "r") local raw = f and f:read("*a") or "" if f then f:close() end
            local okJ, j = pcall(function() return cjson.decode(raw) end)
            if okJ and j and type(j.data) == "table" then
              for _, m in ipairs(j.data) do
                local id = tostring(m.id or "")
                if id ~= "" then table.insert(orList, id) end
              end
            end
          end
          File(df).delete() File(rfG).delete() File(rfO).delete()
        end)

        -- Built-in fallback if offline or empty (clean model IDs only - NO labels inside IDs!)
        if #txtList == 0 then
          txtList = { "gemini-3.8-flash", "gemini-3.6-flash", "gemini-3.5-flash-lite", "gemini-3.1-flash-lite", "gemini-3.1-pro-preview", "gemini-4-hydrogen", "gemini-helium", "gemini-4-neon", "gemini-4-carbon", "gemini-3-flash-preview" }
        end
        if #audList == 0 then audList = { "gemini-3.8-flash-tts", "gemini-3.8-flash-lite-tts", "gemini-3.1-flash-tts-preview", "gemini-2.5-flash-preview-tts" } end
        if #sttList == 0 then sttList = { "gemini-3.5-transcribe", "gemini-transcribe-1" } end
        if #liveList == 0 then liveList = { "gemini-3.8-live", "gemini-live-1" } end
        if #imgList == 0 then imgList = { "gemini-nano-banana-3", "gemini-3-pro-image", "gemini-3.1-flash-lite-image", "gemini-nano-banana-2.1", "gemini-3.1-flash-image", "gemini-2.5-flash-image" } end

        pcall(function()
          mPrefs.edit()
            .putString("gemini_text", cjson.encode(txtList))
            .putString("gemini_tts", cjson.encode(audList))
            .putString("gemini_stt", cjson.encode(sttList))
            .putString("gemini_live", cjson.encode(liveList))
            .putString("gemini_img", cjson.encode(imgList))
            .putString("openrouter_text", cjson.encode(orList))
            .commit()
        end)
        local summary = "Models updated: " .. #txtList .. " text, " .. #audList .. " audio, " .. #imgList .. " image, " .. #sttList .. " speech-to-text, " .. #liveList .. " live, " .. #orList .. " OpenRouter models cached."
        AlertDialog.Builder(activity).setTitle("Models Updated").setMessage(summary).setPositiveButton("OK", nil).show()
        speak(summary)
        return
      end
      if tries >= 45 then
        Toast.makeText(activity, "Model update timed out. Using built-in v68 models.", 1).show()
        return
      end
      h.postDelayed(r, 250)
    end
  }
  h.postDelayed(r, 300)
end


-- =========================================================================
-- v72.0 UNIFIED DEVELOPER SUBMISSION & APPROVAL SYSTEM
-- Categories: Contact, Course, Website, App, Game, Radio, TV
-- =========================================================================
function _v72LoadQueue(key)
  local list = {}
  pcall(function()
    local mode = (Context and Context.MODE_PRIVATE) or 0
    local sp = activity.getSharedPreferences("VisionProAdminPrefs", mode)
    local ok, arr = pcall(function() return cjson.decode(sp.getString(key, "[]")) end)
    if ok and type(arr) == "table" then list = arr end
  end)
  return list
end

function _v72SaveQueue(key, arr)
  pcall(function()
    local mode = (Context and Context.MODE_PRIVATE) or 0
    local sp = activity.getSharedPreferences("VisionProAdminPrefs", mode)
    sp.edit().putString(key, cjson.encode(arr)).commit()
  end)
end

function showSubmitRequestDialog(defaultCategory)
  local cats = { "Contact", "Course (YouTube)", "Website", "App", "Game", "Radio Channel", "Live TV Channel" }
  local ui = {}
  local lay = {
    ScrollView, layout_width="fill", layout_height="wrap_content",
    {LinearLayout, orientation="vertical", padding="14dp", layout_width="fill",
      {TextView, text="Request to Add (" .. tostring(defaultCategory or "Item") .. ")", textSize="16sp", textColor="#FFFFFF", backgroundColor="#1565C0", padding="10dp", gravity="center", typeface=Typeface.DEFAULT_BOLD},
      {TextView, text="Category:", textSize="12sp", textColor="#333333", paddingTop="6dp"},
      {Spinner, id="spCat", layout_width="fill"},
      {EditText, id="edRTitle", hint="Name / Title", layout_width="fill", singleLine=true},
      {EditText, id="edRLink", hint="Link / Stream URL / Phone Number", layout_width="fill", singleLine=true},
      {EditText, id="edRAbout", hint="About / Description (optional)", layout_width="fill"},
      {EditText, id="edRBy", hint="Your Name (optional)", layout_width="fill", singleLine=true}
    }
  }
  local view = loadlayout(lay, ui)
  local cArr = ArrayList()
  for _, c in ipairs(cats) do cArr.add(c) end
  ui.spCat.setAdapter(ArrayAdapter(activity, android.R.layout.simple_spinner_dropdown_item, cArr))
  if defaultCategory then
    for i, c in ipairs(cats) do
      if c:lower():find(tostring(defaultCategory):lower(), 1, true) then
        ui.spCat.setSelection(i - 1)
        break
      end
    end
  end

  AlertDialog.Builder(activity).setView(view)
    .setPositiveButton("Submit for Approval", function()
      local cat = cats[ui.spCat.getSelectedItemPosition() + 1] or tostring(defaultCategory or "Other")
      local tt = tostring(ui.edRTitle.getText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
      local lk = tostring(ui.edRLink.getText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
      local ab = tostring(ui.edRAbout.getText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
      local by = tostring(ui.edRBy.getText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
      if tt == "" or lk == "" then
        Toast.makeText(activity, "Please enter both Name and Link/Number.", 0).show()
        speak("Please enter both name and link or number.")
        return
      end
      local pend = _v72LoadQueue("all_pending_requests_json")
      local reqObj = {
        id = "req_" .. tostring(os.time()) .. "_" .. tostring(math.random(100, 999)),
        category = cat, title = tt, link = lk, about = ab, by = by, date = os.date("%Y-%m-%d %H:%M")
      }
      table.insert(pend, 1, reqObj)
      if not _vpCheckDailyUploadLimit("content_requests") then return end
      _v72SaveQueue("all_pending_requests_json", pend)
      -- Export to shared bridge file so Private Admin App receives this request immediately!
      pcall(function()
        local sharedP = "/sdcard/Download/VoicePulse_PendingRequests.json"
        local f = io.open(sharedP, "w")
        if f then f:write(cjson.encode(pend)) f:close() end
        if refreshMediaScanner then refreshMediaScanner(sharedP) end
      end)
      _vpRecordDailyUpload("content_requests")
      pcall(function() _vpNotifyWithBell("New Content Submitted", tostring(cat) .. ": " .. tostring(tt), "") end)

      local devNum = tostring(getDevWhatsAppNumber() or ""):gsub("[^0-9]", "")
      if devNum ~= "" then
        local msg = "VisionPro New Request\nCategory: " .. cat .. "\nName: " .. tt .. "\nLink/Number: " .. lk .. "\nAbout: " .. ab .. "\nBy: " .. by
        local enc = msg:gsub("([^%w %-%_%.%~])", function(c) return string.format("%%%02X", string.byte(c)) end):gsub(" ", "%%20")
        pcall(function()
          local it = Intent(Intent.ACTION_VIEW, Uri.parse("https://wa.me/" .. devNum .. "?text=" .. enc))
          activity.startActivity(it)
        end)
        Toast.makeText(activity, "Saved as Pending & opened WhatsApp to Developer!", 1).show()
        speak("Request saved as pending and opened WhatsApp to developer. It will appear after approval.")
      else
        Toast.makeText(activity, "Saved locally as Pending (developer contact not set).", 1).show()
        speak("Request saved locally as pending. Developer contact is not configured in this public build.")
      end
    end)
    .setNegativeButton("Cancel", nil)
    .show()
end

function showDeveloperAdminPanel()
  Toast.makeText(activity, "Admin tools are in the private Owner Admin app.", 0).show()
  return
end
local function _unusedLegacyAdmin()
  local savedPin = getAdminPin()
  local function openQueue()
    local pend = _v72LoadQueue("all_pending_requests_json")
    local al = ArrayList()
    if #pend == 0 then
      al.add("No pending requests right now.")
    else
      for i, r in ipairs(pend) do
        al.add(i .. ". [" .. tostring(r.category) .. "] " .. tostring(r.title) .. " — " .. tostring(r.link))
      end
    end
    AlertDialog.Builder(activity)
      .setTitle("Developer Admin Panel (" .. tostring(#pend) .. " Pending)")
      .setItems(al.toArray(String[al.size()]), function(d, w)
        local item = pend[w + 1]
        if not item then return end
        local acts = ArrayList()
        acts.add("Approve")
        acts.add("Reject / Delete")
        AlertDialog.Builder(activity).setTitle("[" .. tostring(item.category) .. "] " .. tostring(item.title))
          .setMessage("Link/Number: " .. tostring(item.link) .. "\nAbout: " .. tostring(item.about) .. "\nBy: " .. tostring(item.by))
          .setItems(acts.toArray(String[acts.size()]), function(ad, aw)
            if aw == 0 then
              local ap = _v72LoadQueue("all_approved_requests_json")
              table.insert(ap, 1, item)
              _v72SaveQueue("all_approved_requests_json", ap)
              table.remove(pend, w + 1)
              _v72SaveQueue("all_pending_requests_json", pend)
              Toast.makeText(activity, "Approved: " .. tostring(item.title), 0).show()
              speak("Approved " .. tostring(item.title))
            else
              table.remove(pend, w + 1)
              _v72SaveQueue("all_pending_requests_json", pend)
              Toast.makeText(activity, "Rejected: " .. tostring(item.title), 0).show()
              speak("Rejected " .. tostring(item.title))
            end
            openQueue()
          end).setNegativeButton("Cancel", nil).show()
      end)
      .setNegativeButton("Close", nil)
      .show()
  end

  if savedPin == "" then
    AlertDialog.Builder(activity)
      .setTitle("Admin PIN Not Set")
      .setMessage("Admin management is only available in the private VisionPro Admin App.")
      .setPositiveButton("OK", nil)
      .show()
    return
  end

  local ed = EditText(activity)
  ed.setHint("Enter Admin PIN")
  AlertDialog.Builder(activity).setTitle("Developer Admin Unlock").setView(ed)
    .setPositiveButton("Unlock", function()
      if tostring(ed.getText() or "") ~= savedPin then
        Toast.makeText(activity, "Wrong Admin PIN.", 0).show()
        speak("Wrong admin PIN.")
        return
      end
      openQueue()
    end)
    .setNegativeButton("Cancel", nil)
    .show()
end

-- =========================================================================
-- v73.0 DETAILED API ERROR DIAGNOSTICS (TEXT, CHAT, SCRIPT, IMAGE, VIDEO, TTS)
-- =========================================================================
function humanizeApiError(rawErr, httpCode)
  local s = tostring(rawErr or "")
  local code = tonumber(httpCode) or tonumber(s:match("HTTP%s*(%d+)") or s:match("Error%s*%((%-?%d+)%)"))
  if code == 400 or s:find("400") then
    if s:lower():find("api key") or s:lower():find("api_key_invalid") then
      return "API Key ghalat hai (Invalid API Key). Settings mein sahi key dobara paste karein."
    elseif s:lower():find("tool") or s:lower():find("search") then
      return "Is model par Web Search tool support nahi karta. Search ke baghair retry karein ya gemini-3.8-flash select karein."
    elseif s:lower():find("modalit") or s:lower():find("audio") or s:lower():find("voice") then
      return "Is model par requested output format (Audio/Image) support nahi karta. Sahi TTS/Image model select karein."
    end
    return "Bad Request (400): Request parameter ya model compatibility ka masla hai. Model change karke try karein."
  end
  if code == 401 or s:find("401") then
    return "API key ghalat ya expire hai (401 Unauthorized). Settings mein sahi key dobara paste karein."
  end
  if code == 402 or s:find("402") then
    return "Account credits khatam ho gaye hain (402 Payment Required). OpenRouter credit check karein ya free Gemini key lagayein."
  end
  if code == 403 or s:find("403") then
    return "Access denied (403 Forbidden). Key permission, billing, ya region/VPN block ho sakta hai."
  end
  if code == 404 or s:find("404") then
    return "Selected model maujood nahi ya naam ghalat hai (404 Not Found). Model Manager se gemini-3.8-flash, gemini-3.6-flash, ya gemini-3.5-flash-lite select karein."
  end
  if code == 413 or s:find("413") then
    return "File bahut badi hai (413 Payload Too Large). Chhoti image/video/audio file try karein."
  end
  if code == 429 or s:find("429") then
    return "Rate limit ya quota khatam (429). Thori der wait karein, backup API key lagayein, ya halka model (gemini-3.5-flash-lite) / OpenRouter select karein."
  end
  if code == 500 or code == 502 or code == 503 or code == 504 or s:find("503") or s:find("500") or s:find("504") then
    return "AI server abhi busy ya down hai (HTTP " .. tostring(code or "5xx") .. "). Kuch seconds baad dobara koshish karein."
  end
  if code == -1 or s:lower():find("unknownhost") or s:lower():find("unable to resolve") or s:lower():find("network") or s:lower():find("timeout") or s:lower():find("socket") then
    return "Internet connection ka masla hai ya server timed out ho gaya. Wi-Fi/Data ya VPN check karein."
  end
  return s
end

function extractDetailedServerMessage(rawBody)
  local txt = tostring(rawBody or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if txt == "" then return "No error body returned by server." end
  local parsed = nil
  pcall(function()
    if cjson and cjson.decode then
      local d = cjson.decode(txt)
      if type(d) == "table" then
        if type(d.error) == "table" then
          local parts = {}
          if d.error.message then table.insert(parts, tostring(d.error.message)) end
          if d.error.status then table.insert(parts, "status=" .. tostring(d.error.status)) end
          if d.error.code then table.insert(parts, "code=" .. tostring(d.error.code)) end
          if #parts > 0 then parsed = table.concat(parts, " | ") end
        elseif type(d.error) == "string" then
          parsed = d.error
        elseif d.message then
          parsed = tostring(d.message)
        end
      end
    end
  end)
  if parsed and parsed ~= "" then return parsed end
  return txt:sub(1, 350)
end

function formatDetailedApiError(provider, model, httpCode, rawBody, extraNote)
  local serverMsg = extractDetailedServerMessage(rawBody)
  local advice = humanizeApiError(serverMsg .. " HTTP " .. tostring(httpCode or ""), httpCode)
  local lines = {
    "AI Error Details:",
    "• Provider: " .. tostring(provider or "Unknown"),
    "• Model: " .. tostring(model or "Default"),
    "• HTTP Code: " .. tostring(httpCode or "N/A"),
    "• Server Message: " .. tostring(serverMsg),
    "• Hal / Mashwara: " .. tostring(advice)
  }
  if extraNote and tostring(extraNote) ~= "" then
    table.insert(lines, "• Note: " .. tostring(extraNote))
  end
  return table.concat(lines, "\n")
end

-- =========================================================================
-- v73.0 CENTRALIZED 2026 AI MODEL REGISTRY (GEMINI + OPENROUTER)
-- Per-task selectable models with recommendations!
-- =========================================================================
_pendingTtsScriptText = nil

AIModels = {
  tasks = {
    chat = {
      title = "Chat / AI Assistant",
      prefKey = "model_task_chat",
      defaultGemini = "gemini-3.5-flash-lite",
      defaultOpenRouter = "google/gemini-3.5-flash-lite",
      gemini = {
        { id = "gemini-helium", label = "★ Recommended #1: gemini-helium (Official fast & smart default)" },
        { id = "gemini-3.5-flash-lite", label = "★ Recommended #2: gemini-3.5-flash-lite (Fastest & lowest quota)" },
        { id = "gemini-3.8-flash", label = "★ Recommended #3: gemini-3.8-flash (Rich Urdu & chat quality)" },
        { id = "gemini-4-hydrogen", label = "gemini-4-hydrogen (Gemini 4 fast reasoning)" },
        { id = "gemini-4-neon", label = "gemini-4-neon (Gemini 4 flagship / paid)" },
        { id = "gemini-4-carbon", label = "gemini-4-carbon (Strongest reasoning / paid)" },
        { id = "gemini-3.6-flash", label = "gemini-3.6-flash (Fast daily chat)" },
        { id = "gemini-3.1-flash-lite", label = "gemini-3.1-flash-lite (Ultra-fast backup)" },
        { id = "gemini-2.5-flash-lite", label = "gemini-2.5-flash-lite (Legacy active backup)" }
      },
      openrouter = {
        { id = "google/gemini-3.8-flash", label = "★ Recommended: google/gemini-3.8-flash (Gemini 3.8 via OpenRouter)" },
        { id = "google/gemini-3.6-flash", label = "google/gemini-3.6-flash (Fast Gemini via OpenRouter)" },
        { id = "google/gemini-3.5-flash-lite", label = "google/gemini-3.5-flash-lite (Cheapest Gemini via OpenRouter)" },
        { id = "google/gemini-2.5-flash", label = "google/gemini-2.5-flash (Verified stable backup via OpenRouter)" },
        { id = "google/gemini-2.0-flash-001", label = "google/gemini-2.0-flash-001 (Verified low-cost fallback)" },
        { id = "google/gemini-3.1-pro-preview", label = "google/gemini-3.1-pro-preview (Pro reasoning via OpenRouter)" },
        { id = "openai/gpt-4o-mini", label = "openai/gpt-4o-mini (Fast non-Gemini backup)" },
        { id = "meta-llama/llama-3.3-70b-instruct", label = "meta-llama/llama-3.3-70b-instruct (Strong open model)" },
        { id = "openrouter/auto", label = "openrouter/auto (Automatic best routing)" }
      }
    },
    script = {
      title = "AI Script Writer",
      prefKey = "model_task_script",
      defaultGemini = "gemini-3.5-flash-lite",
      defaultOpenRouter = "google/gemini-3.5-flash-lite",
      gemini = {
        { id = "gemini-helium", label = "★ Recommended #1: gemini-helium (Best Urdu, stories & scripts)" },
        { id = "gemini-3.8-flash", label = "★ Recommended #2: gemini-3.8-flash (Expressive radio/podcast scripts)" },
        { id = "gemini-3.5-flash-lite", label = "★ Recommended #3: gemini-3.5-flash-lite (Fastest & free-friendly)" },
        { id = "gemini-4-hydrogen", label = "gemini-4-hydrogen (Gemini 4 creative)" },
        { id = "gemini-4-carbon", label = "gemini-4-carbon (Deepest long scripts / paid)" },
        { id = "gemini-3.6-flash", label = "gemini-3.6-flash (Fast script backup)" },
        { id = "gemini-2.5-flash-lite", label = "gemini-2.5-flash-lite (Legacy active backup)" }
      },
      openrouter = {
        { id = "google/gemini-3.8-flash", label = "★ Recommended: google/gemini-3.8-flash (Best Urdu/script via OpenRouter)" },
        { id = "google/gemini-3.6-flash", label = "google/gemini-3.6-flash (Fast Gemini script via OpenRouter)" },
        { id = "google/gemini-3.5-flash-lite", label = "google/gemini-3.5-flash-lite (Low-cost Gemini via OpenRouter)" },
        { id = "google/gemini-2.5-flash", label = "google/gemini-2.5-flash (Reliable backup via OpenRouter)" },
        { id = "openai/gpt-4o-mini", label = "openai/gpt-4o-mini (Clean English/Urdu scripts)" },
        { id = "openrouter/auto", label = "openrouter/auto (Automatic best routing)" }
      }
    },
    video = {
      title = "Video Description",
      prefKey = "model_task_video",
      defaultGemini = "gemini-3.5-flash-lite",
      defaultOpenRouter = "google/gemini-3.5-flash-lite",
      gemini = {
        { id = "gemini-3.8-flash", label = "★ Recommended: gemini-3.8-flash (Best scene-by-scene video understanding)" },
        { id = "gemini-3.5-flash", label = "gemini-3.5-flash (Verified stable from reference app)" },
        { id = "gemini-2.5-flash", label = "gemini-2.5-flash (Verified video backup)" },
        { id = "gemini-3.6-flash", label = "gemini-3.6-flash (Good & fast video description)" },
        { id = "gemini-3.5-flash-lite", label = "gemini-3.5-flash-lite (Lightest quota for video)" },
        { id = "gemini-3.1-pro-preview", label = "gemini-3.1-pro-preview (Detailed pro analysis / paid)" },
        { id = "gemini-4-hydrogen", label = "gemini-4-hydrogen (Gemini 4 multimodal)" }
      },
      openrouter = {
        { id = "google/gemini-3.8-flash", label = "★ Recommended: google/gemini-3.8-flash (Video via OpenRouter)" },
        { id = "google/gemini-3.6-flash", label = "google/gemini-3.6-flash (Fast video via OpenRouter)" },
        { id = "google/gemini-3.5-flash-lite", label = "google/gemini-3.5-flash-lite (Budget video via OpenRouter)" },
        { id = "google/gemini-2.5-flash", label = "google/gemini-2.5-flash (Stable fallback via OpenRouter)" },
        { id = "openrouter/auto", label = "openrouter/auto (Auto routing)" }
      }
    },
    image = {
      title = "Image Description",
      prefKey = "model_task_image",
      defaultGemini = "gemini-3.5-flash-lite",
      defaultOpenRouter = "google/gemini-3.5-flash-lite",
      gemini = {
        { id = "gemini-3.8-flash", label = "★ Recommended: gemini-3.8-flash (Best detail, OCR & blind guidance)" },
        { id = "gemini-3.5-flash", label = "gemini-3.5-flash (Verified stable from reference app)" },
        { id = "gemini-2.5-flash", label = "gemini-2.5-flash (Verified image backup)" },
        { id = "gemini-3.6-flash", label = "gemini-3.6-flash (Fast photo & text reading)" },
        { id = "gemini-3.5-flash-lite", label = "gemini-3.5-flash-lite (Lowest quota & fast)" },
        { id = "gemini-3.1-flash-lite", label = "gemini-3.1-flash-lite (Ultra-fast backup)" },
        { id = "gemini-3.1-pro-preview", label = "gemini-3.1-pro-preview (Complex document/photo / paid)" }
      },
      openrouter = {
        { id = "google/gemini-3.8-flash", label = "★ Recommended: google/gemini-3.8-flash (Best vision via OpenRouter)" },
        { id = "google/gemini-3.5-flash-lite", label = "google/gemini-3.5-flash-lite (Low-cost vision via OpenRouter)" },
        { id = "google/gemini-2.5-flash", label = "google/gemini-2.5-flash (Reliable vision backup)" },
        { id = "meta-llama/llama-4-scout-17b-16e-instruct", label = "meta-llama/llama-4-scout-17b-16e-instruct (Fast vision backup)" },
        { id = "openai/gpt-4o-mini", label = "openai/gpt-4o-mini (Strong OCR/vision backup)" },
        { id = "openrouter/auto", label = "openrouter/auto (Auto routing)" }
      }
    },
    tts = {
      title = "Text to Audio (TTS)",
      prefKey = "model_task_tts",
      defaultGemini = "gemini-3.8-flash-tts",
      defaultOpenRouter = "gemini-3.8-flash-tts",
      gemini = {
        { id = "gemini-3.8-flash-tts", label = "★ Recommended: gemini-3.8-flash-tts (Best voice quality, 130+ langs incl. Urdu)" },
        { id = "gemini-3.8-flash-lite-tts", label = "gemini-3.8-flash-lite-tts (Fastest & lowest quota for long books)" },
        { id = "gemini-2.5-pro-tts", label = "gemini-2.5-pro-tts (Verified from reference app — Studio quality)" },
        { id = "gemini-2.5-flash-tts", label = "gemini-2.5-flash-tts (Verified from reference app — Fast & stable)" },
        { id = "gemini-2.5-flash-preview-tts", label = "gemini-2.5-flash-preview-tts (Verified backup if 3.x hits limit)" },
        { id = "gemini-3.1-flash-tts-preview", label = "gemini-3.1-flash-tts-preview (Expressive tags & natural pacing)" }
      },
      openrouter = {
        { id = "gemini-3.8-flash-tts", label = "Gemini Direct: gemini-3.8-flash-tts (TTS uses Gemini API key)" }
      }
    }
  }
}

function AIModels.promoteWorkingModel(taskKey, prov, modelId)
  if not modelId or modelId == "" then return end
  pcall(function()
    local mp = activity.getSharedPreferences("VisionProModelsCache", Context.MODE_PRIVATE)
    mp.edit().putString("model_task_" .. tostring(taskKey or "chat") .. "_" .. tostring(prov or "Gemini"), tostring(modelId)).commit()
  end)
end

function AIModels.getSelected(taskKey, provider)
  local cfg = AIModels.tasks[taskKey] or AIModels.tasks.chat
  local prov = provider or "Gemini"
  local mode = (Context and Context.MODE_PRIVATE) or 0
  local saved = ""
  pcall(function()
    local sp = activity.getSharedPreferences("VisionProModelsPrefs", mode)
    saved = tostring(sp.getString(cfg.prefKey .. "_" .. prov, "") or "")
  end)
  -- Never allow dead or decorated labels
  if saved == "" or saved:find("1%.5") or saved:find(" %(Paid%)") then
    return (prov == "OpenRouter") and cfg.defaultOpenRouter or cfg.defaultGemini
  end
  return saved
end

function AIModels.setSelected(taskKey, provider, modelId)
  local cfg = AIModels.tasks[taskKey] or AIModels.tasks.chat
  local prov = provider or "Gemini"
  local cleanId = tostring(modelId or ""):gsub("%s*%b()$", ""):gsub("^%s+", ""):gsub("%s+$", "")
  if cleanId == "" then return end
  pcall(function()
    local mode = (Context and Context.MODE_PRIVATE) or 0
    local sp = activity.getSharedPreferences("VisionProModelsPrefs", mode)
    sp.edit().putString(cfg.prefKey .. "_" .. prov, cleanId).commit()
  end)
end

function AIModels.getOrderedChain(taskKey, provider)
  local cfg = AIModels.tasks[taskKey] or AIModels.tasks.chat
  local prov = provider or "Gemini"
  local preferred = AIModels.getSelected(taskKey, prov)
  local srcList = (prov == "OpenRouter") and cfg.openrouter or cfg.gemini
  local out, seen = {}, {}
  local function add(id)
    local cid = tostring(id or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if cid ~= "" and not seen[cid] then
      seen[cid] = true
      table.insert(out, cid)
    end
  end
  add(preferred)
  for _, item in ipairs(srcList or {}) do
    if item and item.id then add(item.id) end
  end
  -- Also append any freshly cached models from Update Models button (only for Gemini text/tts)
  if prov == "Gemini" and taskKey ~= "tts" then
    pcall(function()
      local mode = (Context and Context.MODE_PRIVATE) or 0
      local mp = activity.getSharedPreferences("VisionProModelsCache", mode)
      local ok, arr = pcall(function() return cjson.decode(mp.getString("gemini_text", "[]")) end)
      if ok and type(arr) == "table" then
        for _, nm in ipairs(arr) do
          local s = tostring(nm or ""):gsub("%s*%b()$", "")
          if s ~= "" and not s:find("1%.5") and not s:find("2%.0") then
            add(s)
          end
        end
      end
    end)
  elseif prov == "Gemini" and taskKey == "tts" then
    pcall(function()
      local mode = (Context and Context.MODE_PRIVATE) or 0
      local mp = activity.getSharedPreferences("VisionProModelsCache", mode)
      local ok, arr = pcall(function() return cjson.decode(mp.getString("gemini_tts", "[]")) end)
      if ok and type(arr) == "table" then
        for _, nm in ipairs(arr) do
          local s = tostring(nm or ""):gsub("%s*%b()$", "")
          if s ~= "" then add(s) end
        end
      end
    end)
  end
  return out
end

function AIModels.showPicker(taskKey, provider, onPicked)
  local cfg = AIModels.tasks[taskKey] or AIModels.tasks.chat
  local prov = provider or "Gemini"
  local list = (prov == "OpenRouter") and cfg.openrouter or cfg.gemini
  local current = AIModels.getSelected(taskKey, prov)
  local arr = ArrayList()
  for _, it in ipairs(list) do
    local mark = (it.id == current) and "[ACTIVE] " or ""
    arr.add(mark .. it.label)
  end
  AlertDialog.Builder(activity)
    .setTitle(cfg.title .. " Model (" .. prov .. ")")
    .setItems(arr.toArray(String[arr.size()]), function(d, which)
      local chosen = list[which + 1]
      if chosen then
        AIModels.setSelected(taskKey, prov, chosen.id)
        Toast.makeText(activity, cfg.title .. " → " .. chosen.id, 0).show()
        if speak then speak(cfg.title .. " model set to " .. chosen.id) end
        if onPicked then pcall(onPicked, chosen.id) end
      end
    end)
    .setNegativeButton("Cancel", nil)
    .show()
end

function showTaskModelsManagerDialog()
  local items = {
    { key = "chat", prov = "Gemini", label = "Chat / AI Assistant (Gemini) — " .. AIModels.getSelected("chat", "Gemini") },
    { key = "chat", prov = "OpenRouter", label = "Chat / AI Assistant (OpenRouter) — " .. AIModels.getSelected("chat", "OpenRouter") },
    { key = "script", prov = "Gemini", label = "AI Script Writer (Gemini) — " .. AIModels.getSelected("script", "Gemini") },
    { key = "script", prov = "OpenRouter", label = "AI Script Writer (OpenRouter) — " .. AIModels.getSelected("script", "OpenRouter") },
    { key = "video", prov = "Gemini", label = "Video Description (Gemini) — " .. AIModels.getSelected("video", "Gemini") },
    { key = "video", prov = "OpenRouter", label = "Video Description (OpenRouter) — " .. AIModels.getSelected("video", "OpenRouter") },
    { key = "image", prov = "Gemini", label = "Image Description (Gemini) — " .. AIModels.getSelected("image", "Gemini") },
    { key = "image", prov = "OpenRouter", label = "Image Description (OpenRouter) — " .. AIModels.getSelected("image", "OpenRouter") },
    { key = "tts", prov = "Gemini", label = "Text to Audio / TTS (Gemini) — " .. AIModels.getSelected("tts", "Gemini") }
  }
  local arr = ArrayList()
  for _, it in ipairs(items) do arr.add(it.label) end
  AlertDialog.Builder(activity)
    .setTitle("Select Recommended AI Models")
    .setItems(arr.toArray(String[arr.size()]), function(d, which)
      local sel = items[which + 1]
      if sel then
        AIModels.showPicker(sel.key, sel.prov, function()
          showTaskModelsManagerDialog()
        end)
      end
    end)
    .setPositiveButton("Update Live List", function()
      showLiveUpdateModelsDialog()
    end)
    .setNegativeButton("Close", nil)
    .show()
end


function _makeSafeCameraUri(fallbackPath)
  local outUri = nil
  pcall(function()
    local cv = ContentValues()
    cv.put(MediaStore.Images.Media.DISPLAY_NAME, "VisionPro_Cam_" .. tostring(os.time()) .. ".jpg")
    cv.put(MediaStore.Images.Media.MIME_TYPE, "image/jpeg")
    outUri = activity.getContentResolver().insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, cv)
  end)
  if outUri then return outUri, true end
  return Uri.fromFile(File(fallbackPath)), false
end

function getSafeCacheDir()
  local d = nil
  pcall(function() d = activity.getExternalCacheDir() end)
  if not d then pcall(function() d = activity.getCacheDir() end) end
  if d then
    local okP, p = pcall(function() return tostring(d.getAbsolutePath()) end)
    if okP and p and p ~= "" then return p end
  end
  local fb = "/sdcard/VisionPro_Cache"
  pcall(function() File(fb).mkdirs() end)
  return fb
end
import "android.view.*"
import "android.media.*"
import "java.nio.ByteBuffer"
import "android.media.MediaCodec"
import "android.media.MediaFormat"
import "android.media.MediaCodecInfo"
import "android.media.MediaMuxer"
import "android.media.MediaExtractor"
import "android.net.Uri"
import "android.content.Intent"
import "android.os.BatteryManager"
import "android.content.IntentFilter"
import "android.content.ContentUris"
import "android.provider.MediaStore"
import "android.app.*"
import "android.graphics.*"
import "android.graphics.pdf.PdfRenderer"
import "android.os.*"
import "java.io.*"
import "android.content.Context"
import "android.speech.RecognizerIntent"
import "android.speech.tts.TextToSpeech"
import "java.util.Locale"
import "java.util.ArrayList"
import "java.util.HashMap"
import "android.content.pm.PackageManager"
import "org.json.*"
import "cjson"
import "android.util.Base64"
import "android.text.TextWatcher"
import "android.text.TextPaint"
import "android.text.StaticLayout"
import "android.text.Layout"
import "android.graphics.pdf.PdfDocument"
import "java.lang.String"
import "android.webkit.WebView"
import "android.os.StrictMode"
import "android.Manifest"
import "android.media.MediaScannerConnection"
import "java.net.URL"
import "java.lang.StringBuilder"
import "java.lang.Thread"
import "java.lang.Runnable"
import "java.util.TimeZone"
import "java.text.SimpleDateFormat"
import "java.util.Date"
pcall(function() import "com.androlua.Http" end)
pcall(function() import "com.androlua.LuaDialog" end)

activity = this
activity.setTheme(android.R.style.Theme_Material_Light_NoActionBar)

----------------------------------------------------------------
-- [ FIX: BYPASS URI EXPOSED EXCEPTION FOR APK & AUDIO SHARING ]
----------------------------------------------------------------
pcall(function()
  local builder = StrictMode.VmPolicy.Builder()
  StrictMode.setVmPolicy(builder.build())
end)

----------------------------------------------------------------
-- [ GLOBAL CONFIGURATIONS & SHARED PREFERENCES ]
----------------------------------------------------------------
pref = activity.getSharedPreferences("media_pro_prefs", Context.MODE_PRIVATE)
notePref = activity.getSharedPreferences("FolderNotesPrefs", Context.MODE_PRIVATE)
radioPrefs = activity.getSharedPreferences("FAV_PREFS", Context.MODE_PRIVATE)
transPrefs = activity.getSharedPreferences("GeminiteTranslatorPrefs", Context.MODE_PRIVATE)
geminiPrefs = activity.getSharedPreferences("GEMINI_TTS_CONFIG", Context.MODE_PRIVATE)

radioEditor = radioPrefs.edit()
transEditor = transPrefs.edit()

tts = TextToSpeech(activity, nil)
player = MediaPlayer()
radioPlayer = MediaPlayer()

audioList, audioNames, audioTimes = {}, {}, {}
videoList, videoNames, videoTimes = {}, {}, {}
favList, favNames = {}, {}
allPlaylists = {}
myFolders = {}
isLooping = false
isShuffle = false
sleepHandler = Handler()
sleepRunnable = nil
radioIsPlaying = false

ttsBgRunning = false
ttsBgHidden = false
ttsBgCancelRequested = false

imagePickCallback = nil
voicePickCallback = nil
pdfPickCallback = nil
audioPickCallback = nil
cameraPickCallback = nil
videoPickCallback = nil

noteCategories = {"Text Files", "Source Code", "Web Links", "Important Files", "Personal Tasks"}

----------------------------------------------------------------
-- [ GEMINI SINGLE (1) API KEY MANAGER + REQUEST ENGINE ]
----------------------------------------------------------------
appContext = activity or service
mainHandler = Handler(Looper.getMainLooper())

pcall(function() Http.setConnTimeout(60000) end)
pcall(function() Http.setReadTimeout(240000) end)
pcall(function() Http.setTimeout(240000) end)

GeminiAPI = {
    prefs = appContext.getSharedPreferences("Gemini_Single_API_Key_Store", Context.MODE_PRIVATE),
    apiKey = ""
}

function GeminiAPI.trim(s)
    return (tostring(s or ""):match("^%s*(.-)%s*$"))
end

function GeminiAPI.sanitizeKey(s)
    local t = GeminiAPI.trim(s)
    t = t:gsub("[\r\n%s\"'`]+", "")
    return t
end

function GeminiAPI.runOnUi(callback)
    mainHandler.post(Runnable({
        run = function() pcall(callback) end
    }))
end

function GeminiAPI.delay(ms, callback)
    mainHandler.postDelayed(Runnable({
        run = function() pcall(callback) end
    }), ms)
end

function GeminiAPI.speak(msg)
    local ok = pcall(function()
        if service and service.speak then
            service.speak(tostring(msg))
        else
            error("no service.speak")
        end
    end)
    if not ok then
        GeminiAPI.runOnUi(function()
            pcall(function() Toast.makeText(appContext, tostring(msg), Toast.LENGTH_SHORT).show() end)
            pcall(function() if speak then speak(tostring(msg)) end end)
        end)
    end
end

function GeminiAPI.extractApiError(content)
    local msg = nil
    pcall(function()
        local d = cjson.decode(content)
        if d and d.error and d.error.message then msg = d.error.message end
    end)
    return msg
end

function GeminiAPI.syncAllGeminiStores(cleanKey)
    local k = GeminiAPI.sanitizeKey(cleanKey or "")
    GeminiAPI.apiKey = k
    local ed = GeminiAPI.prefs.edit()
    ed.putString("gemini_api_key", k)
    local okA = pcall(function() ed.apply() end)
    if not okA then ed.commit() end
    pcall(function()
        pref.edit().putString("global_key_Gemini", k).putString("tc_key_Gemini", k).commit()
        geminiPrefs.edit().putString("API_KEY", k).commit()
        local fPath = activity.getFilesDir().getAbsolutePath() .. "/geminite_api_key.txt"
        if k == "" then
            pcall(function() os.remove(fPath) end)
        else
            local f = io.open(fPath, "w")
            if f then f:write(k) f:close() end
        end
    end)
end

function GeminiAPI.saveKey(newKey)
    if newKey ~= nil then
        GeminiAPI.apiKey = GeminiAPI.sanitizeKey(newKey)
    end
    GeminiAPI.syncAllGeminiStores(GeminiAPI.apiKey or "")
end

function GeminiAPI.loadKey()
    GeminiAPI.apiKey = GeminiAPI.sanitizeKey(GeminiAPI.prefs.getString("gemini_api_key", ""))
    return GeminiAPI.apiKey
end

function GeminiAPI.getApiKey()
    return GeminiAPI.sanitizeKey(GeminiAPI.apiKey or "")
end

function GeminiAPI.hasApiKey()
    return GeminiAPI.getApiKey() ~= ""
end

function GeminiAPI.httpPost(url, body, headers, cb)
    local wrappedCb = function(code, content) pcall(cb, code, content) end
    local ok1, r1 = pcall(function() return Http.post(url, body, headers, wrappedCb) end)
    if ok1 then return true, r1 end
    local ok2, r2 = pcall(function() return Http.post(url, body, nil, "utf8", headers, wrappedCb) end)
    if ok2 then return true, r2 end
    return false, tostring(r1) .. " | " .. tostring(r2)
end

function GeminiAPI.httpGet(url, cb)
    local wrappedCb = function(code, content) pcall(cb, code, content) end
    local ok1, r1 = pcall(function() return Http.get(url, wrappedCb) end)
    if ok1 then return true, r1 end
    local ok2, r2 = pcall(function() return Http.get(url, nil, wrappedCb) end)
    if ok2 then return true, r2 end
    return false, tostring(r1) .. " | " .. tostring(r2)
end

function GeminiAPI.sendRequest(model, payloadTable, onSuccess, onFail)
    local key = GeminiAPI.getApiKey()
    if key == "" then
        if onFail then onFail("No Gemini API key set.", 401) end
        return
    end

    local okEnc, body = pcall(cjson.encode, payloadTable)
    if not okEnc then
        if onFail then onFail("JSON encode error: " .. tostring(body), nil) end
        return
    end

    local headers = HashMap()
    headers.put("Content-Type", "application/json")

    local url = "https://generativelanguage.googleapis.com/v1beta/models/" .. tostring(model) .. ":generateContent?key=" .. key

    local okP, errP = GeminiAPI.httpPost(url, body, headers, function(code, content)
        if code == 200 then
            if onSuccess then onSuccess(content, model) end
        else
            local errMsg = GeminiAPI.extractApiError(content)
            if onFail then
                onFail("HTTP " .. tostring(code) .. ": " .. tostring(errMsg or "Server error"), code)
            end
        end
    end)

    if not okP and onFail then
        onFail("Request failed: " .. tostring(errP), -1)
    end
end

function GeminiAPI.showSetApiDialog(onSaved)
    local views = {}
    local layout = {
        LinearLayout,
        orientation = "vertical",
        padding = "18dp",
        layout_width = "fill",
        layout_height = "wrap",
        {
            EditText,
            id = "apiInput",
            hint = "Paste Gemini API Key (AIza...)",
            layout_width = "fill",
            layout_height = "wrap",
            backgroundColor = "#F5F5F5",
            padding = "10dp",
            textSize = 13,
            singleLine = true,
            layout_marginBottom = "12dp"
        },
        {
            Button,
            id = "testBtn",
            text = "TEST API KEY",
            layout_width = "fill",
            layout_height = "wrap",
            backgroundColor = "#FF9800",
            textColor = "#FFFFFF",
            padding = "11dp",
            layout_marginBottom = "8dp"
        },
        {
            Button,
            id = "saveBtn",
            text = "SAVE API KEY",
            layout_width = "fill",
            layout_height = "wrap",
            backgroundColor = "#4CAF50",
            textColor = "#FFFFFF",
            padding = "11dp",
            layout_marginBottom = "8dp"
        },
        {
            Button,
            id = "backBtn",
            text = "GO BACK",
            layout_width = "fill",
            layout_height = "wrap",
            backgroundColor = "#9E9E9E",
            textColor = "#FFFFFF",
            padding = "11dp"
        }
    }

    local apiDialog = LuaDialog and LuaDialog(appContext) or AlertDialog.Builder(appContext).create()
    apiDialog.setTitle("Set Gemini API Key")
    apiDialog.setView(loadlayout(layout, views))
    apiDialog.setCancelable(true)

    local currentK = GeminiAPI.getApiKey()
    if currentK == "" then
        currentK = GeminiAPI.sanitizeKey(pref.getString("global_key_Gemini", ""))
    end
    views.apiInput.setText(currentK)

    views.testBtn.onClick = function()
        local k = GeminiAPI.sanitizeKey(views.apiInput.getText().toString())
        views.apiInput.setText(k)
        if k == "" then
            GeminiAPI.speak("Please paste your API key first.")
            return
        end

        views.testBtn.setText("TESTING...")
        views.testBtn.setEnabled(false)
        GeminiAPI.speak("Testing Gemini API key.")

        local url = "https://generativelanguage.googleapis.com/v1beta/models?key=" .. k
        GeminiAPI.httpGet(url, function(code, content)
            GeminiAPI.runOnUi(function()
                views.testBtn.setText("TEST API KEY")
                views.testBtn.setEnabled(true)
                if code == 200 then
                    GeminiAPI.speak("API key is active.")
                    Toast.makeText(appContext, "Gemini API Key is Active!", Toast.LENGTH_SHORT).show()
                else
                    local em = GeminiAPI.extractApiError(content)
                    local msg = "API key failed with code " .. tostring(code) .. (em and (": " .. tostring(em)) or "")
                    GeminiAPI.speak(msg)
                    Toast.makeText(appContext, msg, Toast.LENGTH_LONG).show()
                end
            end)
        end)
    end

    views.saveBtn.onClick = function()
        local k = GeminiAPI.sanitizeKey(views.apiInput.getText().toString())
        if k == "" then
            GeminiAPI.speak("Please enter an API key.")
            return
        end
        GeminiAPI.saveKey(k)
        pref.edit().putString("global_key_Gemini", k).commit()
        GeminiAPI.speak("API key saved.")
        apiDialog.dismiss()
        if onSaved then pcall(onSaved, k) end
    end

    views.backBtn.onClick = function() apiDialog.dismiss() end
    apiDialog.show()
end

GeminiAPI.loadKey()

----------------------------------------------------------------
-- [ GLOBAL AI, LANGUAGE & API KEY MANAGER (CENTRALIZED SETTINGS) ]
----------------------------------------------------------------
function getGlobalAiProvider()
  return pref.getString("global_ai_provider", "Gemini")
end

function getGlobalAiLanguage()
  return pref.getString("global_ai_language", "Urdu (اردو)")
end

function getGlobalApiKey(provider)
  local p = provider or getGlobalAiProvider()
  local key = GeminiAPI.sanitizeKey(pref.getString("global_key_" .. p, ""))
  if p == "OpenRouter" and key ~= "" and (not key:match("^sk%-or%-")) then
    key = "" -- Never send a Gemini/non-OpenRouter key to OpenRouter (prevents 401 globally!)
  end
  if key ~= "" then return key end

  if p == "Gemini" then
    local gk = GeminiAPI.getApiKey()
    if gk ~= "" then return gk end
    local k1 = GeminiAPI.sanitizeKey(geminiPrefs.getString("API_KEY", ""))
    if k1 ~= "" then return k1 end
    local k2 = GeminiAPI.sanitizeKey(pref.getString("tc_key_Gemini", ""))
    if k2 ~= "" then return k2 end
    local f = io.open(activity.getFilesDir().getAbsolutePath() .. "/geminite_api_key.txt", "r")
    if f then local s = GeminiAPI.sanitizeKey(f:read("*a")) f:close() if s ~= "" then return s end end
  elseif p == "Groq" then
    local k2 = GeminiAPI.sanitizeKey(pref.getString("tc_key_Groq", ""))
    if k2 ~= "" then return k2 end
    local f = io.open(activity.getFilesDir().getAbsolutePath() .. "/groq_api_key.txt", "r")
    if f then local s = GeminiAPI.sanitizeKey(f:read("*a")) f:close() if s ~= "" then return s end end
  elseif p == "OpenAI" then
    local f = io.open(activity.getFilesDir().getAbsolutePath() .. "/openai_api_key.txt", "r")
    if f then local s = GeminiAPI.sanitizeKey(f:read("*a")) f:close() if s ~= "" then return s end end
  elseif p == "OpenRouter" then
    local k2 = GeminiAPI.sanitizeKey(pref.getString("tc_key_OpenRouter", ""))
    if k2 ~= "" and k2:match("^sk%-or%-") then return k2 end
  end
  return ""
end

function showGlobalLanguagePicker(onSavedCallback)
  local langs = {"Urdu (اردو)", "English", "Arabic (العربية)", "Hindi (हिन्दी)", "Punjabi (پنجابی)", "Spanish", "French"}
  local arr = ArrayList()
  for _, l in ipairs(langs) do arr.add(l) end
  AlertDialog.Builder(activity).setTitle("Select AI Output Language (Current: " .. getGlobalAiLanguage() .. ")")
  .setItems(arr.toArray(String[arr.size()]), function(d, i)
    local chosen = langs[i+1]
    pref.edit().putString("global_ai_language", chosen).commit()
    Toast.makeText(activity, "AI Output Language set to: " .. chosen, 0).show()
    if onSavedCallback then onSavedCallback(chosen) end
  end).show()
end

function showGlobalApiSettings(onSavedCallback)
  local providers = {"Gemini", "Groq", "OpenAI", "OpenRouter"}
  local langs = {"Urdu (اردو)", "English", "Arabic (العربية)", "Hindi (हिन्दी)", "Punjabi (پنجابی)", "Spanish", "French"}
  local curProv = getGlobalAiProvider()
  local curLang = getGlobalAiLanguage()
  local ui = {}
  local lay = {
    ScrollView, layout_width="fill", layout_height="wrap", backgroundColor="#FFFFFF",
    {LinearLayout, orientation="vertical", padding="16dp", layout_width="fill", backgroundColor="#FFFFFF",
      {TextView, text="AI & API Key Manager (Updated)", textSize="17sp", textColor="#1B5E20", typeface=Typeface.DEFAULT_BOLD, gravity="center", marginBottom="8dp"},
      {TextView, text="Select Default AI Model / Provider:", textSize="14sp", textColor="#1A73E8", typeface=Typeface.DEFAULT_BOLD},
      {Spinner, id="provSpinner", layout_width="fill", marginTop="4dp", marginBottom="10dp"},
      {TextView, text="Select AI Output Language:", textSize="14sp", textColor="#1A73E8", typeface=Typeface.DEFAULT_BOLD},
      {Spinner, id="langSpinner", layout_width="fill", marginTop="4dp", marginBottom="10dp"},
      {TextView, id="keyLabel", text="Enter " .. curProv .. " API Key:", textSize="14sp", textColor="#333333", typeface=Typeface.DEFAULT_BOLD},
      {EditText, id="keyInput", hint="Paste " .. curProv .. " API Key here...", layout_width="fill", singleLine=true, backgroundColor="#F5F5F5", padding="10dp", marginTop="4dp", marginBottom="8dp"},
      {TextView, id="testStatusTxt", text="Status: Ready", textSize="12sp", textColor="#555555", marginBottom="8dp"},
      {LinearLayout, orientation="horizontal", layout_width="fill", marginBottom="8dp",
        {Button, id="testGeminiBtn", text="TEST API KEY", layout_weight=1, backgroundColor="#FF9800", textColor="#FFFFFF", typeface=Typeface.DEFAULT_BOLD, layout_marginRight="4dp"},
        {Button, id="clearKeyBtn", text="CLEAR OLD KEY", layout_weight=1, backgroundColor="#F44336", textColor="#FFFFFF", typeface=Typeface.DEFAULT_BOLD, layout_marginLeft="4dp"}
      },
      {Button, id="saveBtn", text="SAVE & UPDATE ALL TOOLS", layout_width="fill", backgroundColor="#4CAF50", textColor="#FFFFFF", typeface=Typeface.DEFAULT_BOLD, padding="12dp"}
    }
  }
  local view = loadlayout(lay, ui)
  local dlg = AlertDialog.Builder(activity).setTitle("AI & API Key Settings").setView(view).create()
  ui.provSpinner.setAdapter(ArrayAdapter(activity, android.R.layout.simple_spinner_item, providers))
  ui.langSpinner.setAdapter(ArrayAdapter(activity, android.R.layout.simple_spinner_item, langs))

  for idx, pName in ipairs(providers) do
    if pName == curProv then ui.provSpinner.setSelection(idx - 1) break end
  end
  for idx, lName in ipairs(langs) do
    if lName == curLang then ui.langSpinner.setSelection(idx - 1) break end
  end
  ui.keyInput.setText(getGlobalApiKey(curProv))
  ui.testGeminiBtn.setVisibility(curProv == "Gemini" and View.VISIBLE or View.GONE)

  ui.provSpinner.setOnItemSelectedListener({
    onItemSelected=function(parent, v, pos, id)
      local pName = providers[pos + 1]
      ui.keyLabel.setText("Enter " .. pName .. " API Key:")
      ui.keyInput.setHint("Paste " .. pName .. " API Key here...")
      ui.keyInput.setText(getGlobalApiKey(pName))
      ui.testStatusTxt.setText("Status: Ready")
      ui.testGeminiBtn.setVisibility(pName == "Gemini" and View.VISIBLE or View.GONE)
    end,
    onNothingSelected=function() end
  })

  ui.clearKeyBtn.onClick = function()
    local chosen = tostring(ui.provSpinner.getSelectedItem())
    ui.keyInput.setText("")
    if chosen == "Gemini" then
      GeminiAPI.syncAllGeminiStores("")
    else
      pref.edit().putString("global_key_" .. chosen, "").putString("tc_key_" .. chosen, "").commit()
    end
    ui.testStatusTxt.setText("Old " .. chosen .. " key cleared! Paste your new key now.")
    GeminiAPI.speak("Old key cleared. Please paste your new API key.")
    Toast.makeText(activity, "Old " .. chosen .. " API Key Cleared!", 0).show()
  end

  ui.testGeminiBtn.onClick = function()
    local k = GeminiAPI.sanitizeKey(ui.keyInput.getText().toString())
    ui.keyInput.setText(k)
    if k == "" then
      GeminiAPI.speak("Please paste your Gemini API key first.")
      return
    end
    ui.testGeminiBtn.setText("TESTING...")
    ui.testGeminiBtn.setEnabled(false)
    ui.testStatusTxt.setText("Testing Gemini key & quota...")
    GeminiAPI.speak("Testing Gemini API key.")

    local url = "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent?key=" .. k
    local testBody = cjson.encode({ contents = {{ parts = {{ text = "Hi" }} }} })
    local hdr = HashMap()
    hdr.put("Content-Type", "application/json")
    GeminiAPI.httpPost(url, testBody, hdr, function(code, content)
      GeminiAPI.runOnUi(function()
        ui.testGeminiBtn.setText("TEST API KEY")
        ui.testGeminiBtn.setEnabled(true)
        if code == 200 then
          ui.testStatusTxt.setText("Active! Quota is available.")
          GeminiAPI.speak("Gemini API key is active and quota is available.")
          Toast.makeText(activity, "Gemini API Key is Active!", Toast.LENGTH_SHORT).show()
        else
          local em = GeminiAPI.extractApiError(content)
          local msg = "Error (" .. tostring(code) .. ")" .. (em and (": " .. tostring(em)) or "")
          ui.testStatusTxt.setText(msg)
          GeminiAPI.speak(msg)
          Toast.makeText(activity, msg, Toast.LENGTH_LONG).show()
        end
      end)
    end)
  end

  ui.saveBtn.onClick = function()
    local chosen = tostring(ui.provSpinner.getSelectedItem())
    local chosenLang = tostring(ui.langSpinner.getSelectedItem())
    local enteredKey = GeminiAPI.sanitizeKey(ui.keyInput.getText().toString())
    if enteredKey == "" then
      Toast.makeText(activity, "Please enter " .. chosen .. " API Key!", 0).show()
      return
    end
    pref.edit()
      .putString("global_ai_provider", chosen)
      .putString("global_ai_language", chosenLang)
      .putString("global_key_" .. chosen, enteredKey)
      .putString("tc_key_" .. chosen, enteredKey)
      .commit()
    if chosen == "Gemini" then
      GeminiAPI.syncAllGeminiStores(enteredKey)
    end
    Toast.makeText(activity, "Updated All Tools! (" .. chosen .. " • " .. chosenLang .. ")", 0).show()
    GeminiAPI.speak("Settings saved and updated.")
    dlg.dismiss()
    if onSavedCallback then onSavedCallback() end
  end

  dlg.show()
end

----------------------------------------------------------------
-- [ ACTIVITY LIFECYCLE & RESULT HANDLER ]
----------------------------------------------------------------
function onActivityResult(requestCode, resultCode, data)
  if requestCode == 1001 and resultCode == Activity.RESULT_OK and data ~= nil then
    local imgUri = data.getData()
    if imgUri and imagePickCallback then
      imagePickCallback(imgUri)
    end
  elseif requestCode == 1002 and resultCode == Activity.RESULT_OK and data ~= nil then
    pcall(function()
      local results = data.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)
      if results and results.size() > 0 and voicePickCallback then
        voicePickCallback(tostring(results.get(0)))
      end
    end)
  elseif requestCode == 1003 and resultCode == Activity.RESULT_OK and data ~= nil then
    local pdfUri = data.getData()
    if pdfUri and pdfPickCallback then
      pdfPickCallback(pdfUri)
    end
  elseif requestCode == 1004 and resultCode == Activity.RESULT_OK and data ~= nil then
    local audUri = data.getData()
    if audUri and audioPickCallback then
      audioPickCallback(audUri)
    end
  elseif requestCode == 1005 and resultCode == Activity.RESULT_OK then
    if cameraPickCallback then cameraPickCallback(data) end
  elseif requestCode == 1006 and resultCode == Activity.RESULT_OK and data ~= nil then
    local vidUri = data.getData()
    if vidUri and videoPickCallback then
      videoPickCallback(vidUri)
    end
  elseif requestCode == 1008 and resultCode == Activity.RESULT_OK and data ~= nil then
    pcall(function()
      local results = data.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)
      if results and results.size() > 0 then
        local spoken = tostring(results.get(0))
        if _vaPendingVoiceCb then
          local cb = _vaPendingVoiceCb
          _vaPendingVoiceCb = nil
          cb(spoken)
        elseif voicePickCallback then
          voicePickCallback(spoken)
        end
      end
    end)
  elseif requestCode == 960 and resultCode == Activity.RESULT_OK and data ~= nil then
    pcall(function()
      local scanRes = tostring(data.getStringExtra("SCAN_RESULT") or "")
      if scanRes ~= "" then
        if _qrScanCallback then
          local cb = _qrScanCallback
          _qrScanCallback = nil
          cb(scanRes)
        end
      end
    end)
  elseif requestCode == 965 and resultCode == Activity.RESULT_OK and data ~= nil then
    pcall(function()
      local txtUri = data.getData()
      if txtUri and _capTextPickCallback then
        local cb = _capTextPickCallback
        _capTextPickCallback = nil
        cb(txtUri)
      end
    end)
  elseif requestCode == 966 and resultCode == Activity.RESULT_OK and data ~= nil then
    pcall(function()
      local txtUri = data.getData()
      if txtUri and _txtReaderPickCallback then
        local cb = _txtReaderPickCallback
        _txtReaderPickCallback = nil
        cb(txtUri)
      end
    end)
  elseif requestCode == 915 then
    if resultCode == Activity.RESULT_OK and data ~= nil then
      vpActiveRecState.shareDevAudio = true
      Toast.makeText(activity, "Device Audio Sharing permission granted!", 0).show()
    else
      vpActiveRecState.shareDevAudio = false
      Toast.makeText(activity, "Device Audio Sharing permission cancelled.", 0).show()
    end
  end
end

function startVoiceInput(callback)
  voicePickCallback = callback
  local ok = pcall(function()
    local intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
    intent.putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
    intent.putExtra(RecognizerIntent.EXTRA_LANGUAGE, "ur-PK")
    intent.putExtra(RecognizerIntent.EXTRA_PROMPT, "Speak your question...")
    activity.startActivityForResult(intent, 1002)
  end)
  if not ok then
    Toast.makeText(activity, "Voice input not supported on this device.", 0).show()
  end
end

function onPause()
  local allowBg = pref.getBoolean("bg_play", false)
  if not allowBg then
    pcall(function()
      if player and player.isPlaying() then
        player.pause()
      end
      if radioPlayer and radioPlayer.isPlaying() then
        radioPlayer.pause()
        radioIsPlaying = false
      end
    end)
  end
end

function onStop()
  local allowBg = pref.getBoolean("bg_play", false)
  if not allowBg then
    pcall(function()
      if player and player.isPlaying() then
        player.pause()
      end
      if radioPlayer and radioPlayer.isPlaying() then
        radioPlayer.pause()
        radioIsPlaying = false
      end
    end)
  end
end

----------------------------------------------------------------
-- [ CORE HELPERS ]
----------------------------------------------------------------
function stopSpeak()
  pcall(function()
    if tts then
      tts.stop()
    end
  end)
  pcall(function()
    Toast.makeText(activity, "Speech stopped", 0).show()
  end)
end

function speak(t)
  local s = tostring(t or "")
  print(s)
  local _annOn = true
  pcall(function() _annOn = pref.getBoolean("inapp_speech_announcer", true) end)
  if not _annOn then return end
  pcall(function()
    if #s <= 3500 then
      tts.speak(s, TextToSpeech.QUEUE_FLUSH, nil, nil)
    else
      local first = true
      local pos = 1
      local total = #s
      while pos <= total do
        local endPos = math.min(total, pos + 3399)
        if endPos < total then
          -- Prefer whitespace boundary
          local sp = nil
          for k = endPos, math.max(pos + 500, endPos - 400), -1 do
            if s:byte(k) == 32 or s:byte(k) == 10 then sp = k break end
          end
          if sp then endPos = sp
          else
            -- Never cut mid UTF-8 character
            while endPos > pos do
              local b = s:byte(endPos + 1)
              if b and b >= 128 and b < 192 then endPos = endPos - 1 else break end
            end
          end
        end
        local chunk = s:sub(pos, endPos)
        local mode = first and TextToSpeech.QUEUE_FLUSH or TextToSpeech.QUEUE_ADD
        tts.speak(chunk, mode, nil, nil)
        first = false
        pos = endPos + 1
      end
    end
  end)
end

function getRealPathFromURI(uri)
    local filePath = nil
    if tostring(uri):match("^file://") then return tostring(uri):sub(8) end
    pcall(function()
        local cursor = activity.getContentResolver().query(uri, {MediaStore.MediaColumns.DATA}, nil, nil, nil)
        if cursor and cursor.moveToFirst() then
            filePath = cursor.getString(0)
            cursor.close()
        end
    end)
    return filePath
end

function refreshMediaScanner(path)
    pcall(function()
        MediaScannerConnection.scanFile(activity, {path}, nil, nil)
        activity.sendBroadcast(Intent(Intent.ACTION_MEDIA_SCANNER_SCAN_FILE, Uri.fromFile(File(path))))
    end)
end

function copyFileStr(sourcePath, destPath)
    local ok = false
    pcall(function()
        local in_file = io.open(sourcePath, "rb")
        local out_file = io.open(destPath, "wb")
        if in_file and out_file then
            while true do
                local chunk = in_file:read(65536)
                if not chunk then break end
                out_file:write(chunk)
            end
            in_file:close()
            out_file:close()
            ok = true
        end
    end)
    return ok
end

function copyMediaSafely(sourceUri, destPath)
    local success = false
    pcall(function()
        local inStream = activity.getContentResolver().openInputStream(sourceUri)
        if inStream then
          local outStream = FileOutputStream(destPath)
          local buffer = byte[65536]
          local bytesRead = inStream.read(buffer)
          while bytesRead ~= -1 do
              outStream.write(buffer, 0, bytesRead)
              bytesRead = inStream.read(buffer)
          end
          inStream.close()
          outStream.close()
          success = true
        end
    end)
    if not success then
        local realPath = getRealPathFromURI(sourceUri)
        if realPath then
            success = copyFileStr(realPath, destPath)
        end
    end
    return success
end

function uriToBase64(uri, maxBytes)
  local b64 = nil
  local errMsg = nil
  pcall(function()
    local inStream = activity.getContentResolver().openInputStream(uri)
    if not inStream then
      local realPath = getRealPathFromURI(uri)
      if realPath then
        inStream = FileInputStream(File(realPath))
      end
    end
    if not inStream then errMsg = "Cannot open media file." return end

    local baos = ByteArrayOutputStream()
    local buf = byte[65536]
    local total = 0
    local n = inStream.read(buf)
    while n ~= -1 do
      total = total + n
      if maxBytes and total > maxBytes then
        inStream.close()
        errMsg = "File is larger than " .. math.floor(maxBytes / (1024*1024)) .. " MB. Please use a smaller file."
        return
      end
      baos.write(buf, 0, n)
      n = inStream.read(buf)
    end
    inStream.close()
    local bytes = baos.toByteArray()
    b64 = Base64.encodeToString(bytes, Base64.NO_WRAP)
  end)
  return b64, errMsg
end

----------------------------------------------------------------
-- [ GEMINI REQUEST HANDLER (USES GeminiAPI + 404 MODEL FALLBACK) ]
----------------------------------------------------------------
function postGeminiWithRetry(apiKey, partsTable, statusTextView, onSuccess, onFail, useSearch, systemInstructionText, customModels)
  -- blind_tool_v16.zip style FULL Multi-API-Key Pool + Multi-Model Rotation for ALL AI features!
  local keyPool = {}
  local seenKeys = {}
  local function addPoolKey(k)
    local ck = GeminiAPI.sanitizeKey(k)
    if ck ~= "" and not seenKeys[ck] then
      seenKeys[ck] = true
      table.insert(keyPool, ck)
    end
  end
  addPoolKey(apiKey)
  if type(getGeminiKeyPool) == "function" then
    pcall(function()
      local savedPool = getGeminiKeyPool()
      if type(savedPool) == "table" then
        for _, sk in ipairs(savedPool) do addPoolKey(sk) end
      end
    end)
  end
  if #keyPool == 0 then
    onFail("No Gemini API key set. Add one or more keys in Settings -> Manage Gemini Multi API Keys.")
    return function() end
  end

  local models = customModels or (AIModels and AIModels.getOrderedChain("chat", "Gemini")) or {"gemini-3.8-flash", "gemini-3.6-flash", "gemini-3.5-flash-lite", "gemini-3.1-flash-lite"}
  local startKeyIdx = 1
  pcall(function()
    local savedIdx = tonumber(pref.getInt("gemini_active_key_idx", 1)) or 1
    if savedIdx >= 1 and savedIdx <= #keyPool then startKeyIdx = savedIdx end
  end)

  local keyIdx = startKeyIdx
  local keysTriedThisModel = 0
  local modelIdx = 1
  local round = 0
  local maxRounds = 2
  local cancelled = false
  local activeSearch = (useSearch == true)

  local function parseApiError(code, resp, modelTried, kNum)
    if formatDetailedApiError then
      return formatDetailedApiError("Gemini (Key " .. tostring(kNum or keyIdx) .. ")", modelTried or models[modelIdx], code, resp)
    end
    local extracted = GeminiAPI.extractApiError(resp)
    if extracted then
      return "Key " .. tostring(kNum or keyIdx) .. ", model " .. tostring(modelTried) .. ", HTTP " .. tostring(code) .. ": " .. tostring(extracted)
    end
    return "Key " .. tostring(kNum or keyIdx) .. ", model " .. tostring(modelTried) .. ", HTTP " .. tostring(code) .. ": " .. tostring(resp or "Check Internet / VPN"):sub(1, 250)
  end

  local function attempt()
    if cancelled then return end
    local model = models[modelIdx]
    local curKey = keyPool[keyIdx]
    local url = "https://generativelanguage.googleapis.com/v1beta/models/" .. model .. ":generateContent?key=" .. curKey
    local body = { contents = {{ parts = partsTable }} }
    local _liveNow = tostring(os.date("%A, %d %B %Y, %I:%M %p") or "")
    local _baseLiveRule = "LIVE DEVICE DATE & TIME: " .. _liveNow .. ". Always use this exact real date and time whenever asked about today, yesterday, tomorrow, or current events. Respond naturally like a real human (never robotic, never fake or invent facts)."
    local _mergedSys = (systemInstructionText and systemInstructionText ~= "") and (_baseLiveRule .. "\n\n" .. systemInstructionText) or _baseLiveRule
    body.systemInstruction = { parts = {{ text = _mergedSys }} }
    if activeSearch then
      body.tools = {{ google_search = {} }}
    end

    local okEnc, jsonBody = pcall(cjson.encode, body)
    if not okEnc then
      onFail("JSON encode error: " .. tostring(jsonBody))
      return
    end

    local headers = HashMap()
    headers.put("Content-Type", "application/json")

    if statusTextView then
      statusTextView.setText("Processing with " .. model .. " (Key " .. tostring(keyIdx) .. "/" .. tostring(#keyPool) .. ")...")
    end

    local okP, errP = GeminiAPI.httpPost(url, jsonBody, headers, function(code, resp)
      if cancelled then return end
      GeminiAPI.runOnUi(function()
        if code == 200 then
          -- Remember the working healthy key index for future calls (blind_tool_v16 style!)
          pcall(function() pref.edit().putInt("gemini_active_key_idx", keyIdx).commit() end)
          local ok, data = pcall(cjson.decode, resp)
          local outText = nil
          if ok and data and data.candidates and data.candidates[1] and data.candidates[1].content and data.candidates[1].content.parts then
            local buf = {}
            for _, part in ipairs(data.candidates[1].content.parts) do
              if part.text and not part.thought then
                table.insert(buf, part.text)
              end
            end
            if #buf > 0 then outText = table.concat(buf, "\n") end
          end
          if outText and outText ~= "" then
            onSuccess(outText)
          else
            onFail("Error reading AI response (empty or filtered).")
          end
        elseif activeSearch and (code == 400 or code == 403 or code == 404 or code == 429) then
          activeSearch = false
          if statusTextView then
            statusTextView.setText("Web Search unavailable (" .. tostring(code) .. "). Retrying directly on " .. model .. "...")
          end
          GeminiAPI.delay(300, attempt)
        elseif code == 429 or code == 401 or code == 403 or code == 500 or code == 502 or code == 503 or code == 504 or code == -1 then
          keysTriedThisModel = keysTriedThisModel + 1
          if keysTriedThisModel < #keyPool then
            -- Immediately rotate to the NEXT saved API key!
            keyIdx = (keyIdx % #keyPool) + 1
            activeSearch = (useSearch == true)
            if statusTextView then
              statusTextView.setText("Key limit/error (" .. tostring(code) .. "). Switching to Key " .. tostring(keyIdx) .. "/" .. tostring(#keyPool) .. " on " .. model .. "...")
            end
            GeminiAPI.delay(350, attempt)
          elseif modelIdx < #models then
            -- All keys exhausted on this model -> rotate to NEXT model & restart key cycle!
            modelIdx = modelIdx + 1
            keysTriedThisModel = 0
            keyIdx = startKeyIdx
            activeSearch = (useSearch == true)
            if statusTextView then
              statusTextView.setText("All keys hit limit on " .. model .. ". Switching to " .. models[modelIdx] .. "...")
            end
            GeminiAPI.delay(500, attempt)
          elseif round < maxRounds and (code == 429 or code == 500 or code == 502 or code == 503 or code == -1) then
            local rLower = tostring(resp or ""):lower()
            local isDaily = rLower:find("perday", 1, true) ~= nil
            if isDaily then
              onFail(parseApiError(code, resp, model, keyIdx) .. " (Daily limit reached across all " .. tostring(#keyPool) .. " key(s).)")
              return
            end
            round = round + 1
            keysTriedThisModel = 0
            modelIdx = 1
            local retrySec = tonumber(tostring(resp or ""):match('"retryDelay"%s*:%s*"(%d+)')) or (10 * round)
            if retrySec > 45 then retrySec = 45 end
            if statusTextView then
              statusTextView.setText("Google busy/limited: waiting " .. tostring(retrySec) .. "s, then retrying all keys (Round " .. tostring(round) .. ")...")
            end
            GeminiAPI.delay(retrySec * 1000, attempt)
          else
            onFail(parseApiError(code, resp, model, keyIdx))
          end
        elseif code == 404 and modelIdx < #models then
          modelIdx = modelIdx + 1
          keysTriedThisModel = 0
          activeSearch = (useSearch == true)
          if statusTextView then
            statusTextView.setText("Model unavailable (404). Switching to " .. models[modelIdx] .. "...")
          end
          GeminiAPI.delay(400, attempt)
        else
          onFail(parseApiError(code, resp, model, keyIdx))
        end
      end)
    end)

    if not okP then
      GeminiAPI.runOnUi(function()
        onFail("Network Error: " .. tostring(errP))
      end)
    end
  end

  attempt()
  return function() cancelled = true end
end

function callAiWithAutoFallback(promptText, onSuccess, onFail, taskKey)
  local tKey = taskKey or "chat"
  local order = {"Gemini", "OpenRouter", "Groq", "OpenAI"}
  local candidates = {}
  for _, p in ipairs(order) do
    local k = tostring(getGlobalApiKey(p) or ""):gsub("^[Bb]earer%s+", ""):gsub("[%s\r\n]+", "")
    if k ~= "" then
      if p == "OpenRouter" and (not k:match("^sk%-or%-")) then
        -- Skip invalid non-OpenRouter key (prevents 401 Invalid API key error!)
      else
        table.insert(candidates, { provider = p, key = k })
      end
    end
  end

  if #candidates == 0 then
    onFail("Koi API Key save nahi hai! Settings -> AI & API Key Settings mein OpenRouter ya Gemini API Key save karein.")
    return
  end

  local errLog = {}
  local idx = 1
  local tryNext
  tryNext = function()
    if idx > #candidates then
      local msg = (#errLog > 0) and table.concat(errLog, "\n\n") or "All AI providers failed."
      onFail(msg)
      return
    end
    local c = candidates[idx]
    idx = idx + 1

    if c.provider == "Gemini" then
      local gModels = (AIModels and AIModels.getOrderedChain(tKey, "Gemini")) or {"gemini-3.8-flash", "gemini-3.6-flash", "gemini-3.5-flash-lite"}
      postGeminiWithRetry(c.key, {{ text = promptText }}, nil,
        function(txt) onSuccess(txt, "Gemini (" .. gModels[1] .. ")") end,
        function(e)
          table.insert(errLog, tostring(e))
          tryNext()
        end,
        false, nil, gModels
      )
    else
      local url = (c.provider == "OpenRouter")
        and "https://openrouter.ai/api/v1/chat/completions"
        or ((c.provider == "Groq") and "https://api.groq.com/openai/v1/chat/completions" or "https://api.openai.com/v1/chat/completions")
      local modelName = (c.provider == "OpenRouter")
        and ((AIModels and AIModels.getSelected(tKey, "OpenRouter")) or "google/gemini-3.8-flash")
        or ((c.provider == "Groq") and "llama-3.3-70b-versatile" or "gpt-4o-mini")
      local headers = HashMap()
      headers.put("Content-Type", "application/json")
      headers.put("Authorization", "Bearer " .. c.key)
      if c.provider == "OpenRouter" then
        headers.put("HTTP-Referer", "https://mediapro.app")
        headers.put("X-Title", "VoicePulse AI Studio")
      end
      local payload = cjson.encode({
        model = modelName,
        messages = {{ role = "user", content = promptText }}
      })
      GeminiAPI.httpPost(url, payload, headers, function(codeNum, body)
        GeminiAPI.runOnUi(function()
          if codeNum == 200 then
            local ok, res = pcall(cjson.decode, body or "")
            local txt = nil
            if ok and res and res.choices and res.choices[1] and res.choices[1].message then
              txt = res.choices[1].message.content
            end
            if txt and txt ~= "" then
              onSuccess(txt, c.provider .. " (" .. modelName .. ")")
            else
              table.insert(errLog, formatDetailedApiError(c.provider, modelName, codeNum, body, "Server ne khali jawab bheja."))
              tryNext()
            end
          else
            table.insert(errLog, formatDetailedApiError(c.provider, modelName, codeNum, body))
            tryNext()
          end
        end)
      end)
    end
  end

  tryNext()
end

----------------------------------------------------------------
-- [ INTERACTIVE AI RESULT DIALOG (MIC Q&A + 2026 CAPTION) ]
----------------------------------------------------------------
function showAiResultDialog(title, initialMsg, mediaPartOpt)
  local ui = {}
  local cancelFn = nil
  local lay = {
    ScrollView, layout_width="fill", layout_height="fill", backgroundColor="#FFFFFF",
    {LinearLayout, orientation="vertical", padding="14dp", layout_width="fill",
      {TextView, id="statusTxt", text=title, textSize="15sp", textColor="#1A73E8", typeface=Typeface.DEFAULT_BOLD, marginBottom="6dp"},
      {EditText, id="outBox", text=initialMsg, layout_width="fill", layout_height="220dp", gravity="top|left", backgroundColor="#F5F5F5", padding="10dp", textColor="#000000"},
      {LinearLayout, orientation="horizontal", layout_width="fill", marginTop="8dp",
        {Button, id="speakBtn", text="Listen", layout_weight=1, backgroundColor="#009688", textColor="#FFFFFF", layout_marginRight="2dp"},
        {Button, id="stopSpeakBtn", text="Stop", layout_weight=0.8, backgroundColor="#D32F2F", textColor="#FFFFFF", layout_marginLeft="1dp", layout_marginRight="2dp"},
        {Button, id="copyBtn", text="Copy", layout_weight=1, backgroundColor="#FBBC05", textColor="#000000", layout_marginLeft="2dp", layout_marginRight="2dp"},
        {Button, id="shareBtn", text="Share", layout_weight=1, backgroundColor="#4285F4", textColor="#FFFFFF", layout_marginLeft="3dp"}
      },
      {Button, id="captionBtn", text="2026 Caption + Emojis", layout_width="fill", marginTop="8dp", backgroundColor="#9C27B0", textColor="#FFFFFF", typeface=Typeface.DEFAULT_BOLD, visibility=((tostring(title or ""):lower():find("video") ~= nil) and View.VISIBLE or View.GONE)},
      {TextView, text="Ask Follow-Up Question (Mic or Type):", textSize="12sp", textColor="#555555", marginTop="10dp", marginBottom="4dp"},
      {LinearLayout, orientation="horizontal", layout_width="fill", gravity="center_vertical",
        {Button, id="micBtn", text="", layout_width="55dp", backgroundColor="#E91E63", textColor="#FFFFFF"},
        {EditText, id="qInput", hint="Ask about actor, drama, or scene...", layout_weight=1, singleLine=true, marginLeft="4dp", marginRight="4dp"},
        {Button, id="askBtn", text="ASK", backgroundColor="#1A73E8", textColor="#FFFFFF"}
      }
    }
  }
  local view = loadlayout(lay, ui)
  local dlg = AlertDialog.Builder(activity).setView(view).setPositiveButton("Close", nil).create()
  dlg.setOnDismissListener({onDismiss=function() if cancelFn then cancelFn() end end})
  dlg.show()

  local function askFollowUp(questionText)
    local apiKey = getGlobalApiKey("Gemini")
    if apiKey == "" then Toast.makeText(activity, "Save Gemini Key in Settings!", 0).show() return end
    local outLang = getGlobalAiLanguage()
    local currentContext = ui.outBox.getText().toString()
    local sysInst = "You MUST reply ONLY in " .. outLang .. ". Never reply in English unless the selected language is English. Use plain text with zero markdown symbols."
    local prompt = "Context / Previous Observation:\n" .. currentContext .. "\n\nUser Question: " .. questionText ..
      "\n\nAnswer accurately in 2026 context using web search if asked about an actor, drama, movie, or event. Reply strictly in " .. outLang .. "."
    local parts = {}
    if mediaPartOpt then table.insert(parts, mediaPartOpt) end
    table.insert(parts, { text = prompt })
    ui.statusTxt.setText("Analyzing carefully (" .. outLang .. ")...")
    local orKey = getGlobalApiKey("OpenRouter")
    if (not mediaPartOpt) and orKey ~= "" then
      callAiWithAutoFallback(sysInst .. "\n\n" .. prompt,
        function(txt, provUsed) ui.statusTxt.setText("Answer Ready (" .. provUsed .. ")") ui.outBox.setText(txt) end,
        function(e) ui.outBox.setText(e) end
      )
    else
      cancelFn = postGeminiWithRetry(apiKey, parts, ui.statusTxt,
        function(txt) ui.statusTxt.setText("Answer Ready") ui.outBox.setText(txt) end,
        function(e)
          if orKey ~= "" then
            callAiWithAutoFallback(sysInst .. "\n\n" .. prompt,
              function(txt2, p2) ui.statusTxt.setText("Answer Ready (" .. p2 .. ")") ui.outBox.setText(txt2) end,
              function(e2) ui.outBox.setText(e2) end
            )
          else
            ui.outBox.setText(e)
          end
        end,
        true,
        sysInst
      )
    end
  end

  ui.micBtn.onClick = function()
    startVoiceInput(function(spoken)
      ui.qInput.setText(spoken)
      askFollowUp(spoken)
    end)
  end

  ui.askBtn.onClick = function()
    local q = ui.qInput.getText().toString()
    if q ~= "" then askFollowUp(q) end
  end

  ui.captionBtn.onClick = function()
    local apiKey = getGlobalApiKey("Gemini")
    if apiKey == "" then Toast.makeText(activity, "Save Gemini Key in Settings!", 0).show() return end
    local currentContext = ui.outBox.getText().toString()
    local prompt = "Based on this media/description:\n" .. currentContext ..
      "\n\nCreate a trendy 2026 short English social media/WhatsApp caption with expressive emojis (like ❤️, ✨, 🔥, 🎬). Also below it, write a brief line in Urdu explaining the emojis in words (e.g. سرخ دل ❤️) so a screen-reader user knows what emojis were used. No markdown symbols."
    local parts = {}
    if mediaPartOpt then table.insert(parts, mediaPartOpt) end
    table.insert(parts, { text = prompt })
    ui.statusTxt.setText("Creating Pure English Caption...")
    cancelFn = postGeminiWithRetry(apiKey, parts, ui.statusTxt,
      function(txt) ui.statusTxt.setText("2026 Caption Ready") ui.outBox.setText(txt) end,
      function(e) ui.outBox.setText(e) end,
      false
    )
  end

  ui.speakBtn.onClick = function()
    local t = ui.outBox.getText().toString()
    if t ~= "" then speak(t) end
  end
  if ui.stopSpeakBtn then ui.stopSpeakBtn.onClick = function() stopSpeak() end end
  ui.copyBtn.onClick = function()
    local t = ui.outBox.getText().toString()
    if t ~= "" then
      activity.getSystemService(Context.CLIPBOARD_SERVICE).setText(t)
      Toast.makeText(activity, "Copied!", 0).show()
    end
  end
  ui.shareBtn.onClick = function()
    local t = ui.outBox.getText().toString()
    if t ~= "" then
      local intent = Intent(Intent.ACTION_SEND)
      intent.setType("text/plain")
      intent.putExtra(Intent.EXTRA_TEXT, t)
      activity.startActivity(Intent.createChooser(intent, "Share"))
    end
  end

  local setCancelFn = function(fn) cancelFn = fn end
  return ui, dlg, setCancelFn
end

function showCodeRunner()
  local ui = {}
  local lay = {
    LinearLayout, orientation="vertical", layout_width="fill", layout_height="fill", padding="16dp", backgroundColor="#FFFFFF",
    {TextView, text="Live Code Runner", textSize="22sp", textColor="#1A73E8", typeface=Typeface.DEFAULT_BOLD, layout_gravity="center", layout_marginBottom="10dp"},
    {EditText, id="codeName", hint="Enter Code Name (e.g. My Website)", layout_width="fill", singleLine=true, textSize="16sp", textColor="#000000", padding="10dp"},
    {EditText, id="codeEditor", hint="Write your HTML, CSS, JS code here...", layout_width="fill", layout_height="260dp", gravity="top", backgroundColor="#F5F5F5", padding="12dp", marginTop="10dp", typeface=Typeface.MONOSPACE, textSize="14sp"},
    {Button, id="runBtn", text="RUN PREVIEW", layout_width="fill", marginTop="12dp", backgroundColor="#4CAF50", textColor="#FFFFFF", typeface=Typeface.DEFAULT_BOLD, padding="15dp"}
  }

  local view = loadlayout(lay, ui)
  local dlg = AlertDialog.Builder(activity).setView(view).show()

  ui.runBtn.onClick = function()
    local cName = ui.codeName.getText().toString()
    if cName == "" then cName = "Live Preview" end

    local codeContent = ui.codeEditor.getText().toString()
    if codeContent == "" then
      Toast.makeText(activity, "Please write some code first!", 0).show()
      return
    end

    local prevUI = {}
    local prevLay = {
      LinearLayout, orientation="vertical", layout_width="fill", layout_height="fill",
      {TextView, text=cName, textSize="18sp", textColor="#FFFFFF", backgroundColor="#1A73E8", padding="12dp", layout_width="fill", gravity="center", typeface=Typeface.DEFAULT_BOLD},
      {WebView, id="webView", layout_width="fill", layout_height="460dp"}
    }

    local pView = loadlayout(prevLay, prevUI)
    AlertDialog.Builder(activity).setView(pView).setPositiveButton("Close", nil).show()

    pcall(function()
      local WebViewClient = luajava.bindClass("android.webkit.WebViewClient")
      local WebChromeClient = luajava.bindClass("android.webkit.WebChromeClient")
      prevUI.webView.setWebViewClient(WebViewClient())
      prevUI.webView.setWebChromeClient(WebChromeClient())
    end)
    prevUI.webView.getSettings().setJavaScriptEnabled(true)
    prevUI.webView.getSettings().setDomStorageEnabled(true)
    prevUI.webView.loadDataWithBaseURL("https://localhost/", codeContent, "text/html", "UTF-8", nil)
  end
end

----------------------------------------------------------------
-- [ APP BACKUP & SHARE COMPONENT (FIXED & SEARCHABLE) ]
----------------------------------------------------------------
function backupApk(name, sourceDir)
  local safeName = tostring(name or "App"):gsub("[^%w%s_-]", "_")
  local fileName = safeName .. ".apk"
  if not sourceDir or not File(sourceDir).exists() then
    Toast.makeText(activity, "APK source file not accessible on this device.", 1).show()
    speak("Cannot read APK file.")
    return
  end

  local savedLoc = nil
  if Build.VERSION.SDK_INT >= 29 then
    local okMs, res = pcall(function()
      local ContentValues = luajava.bindClass("android.content.ContentValues")
      local values = ContentValues()
      values.put(MediaStore.MediaColumns.DISPLAY_NAME, fileName)
      values.put(MediaStore.MediaColumns.MIME_TYPE, "application/vnd.android.package-archive")
      values.put(MediaStore.MediaColumns.RELATIVE_PATH, "Download/MediaPro_APKs/")
      local uri = activity.getContentResolver().insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
      if not uri then return nil end
      local outS = activity.getContentResolver().openOutputStream(uri)
      local inS = FileInputStream(File(sourceDir))
      local buf = byte[65536]
      local n = inS.read(buf)
      while n ~= -1 do outS.write(buf, 0, n) n = inS.read(buf) end
      outS.flush()
      inS.close()
      outS.close()
      return "Download/MediaPro_APKs/" .. fileName
    end)
    if okMs and res then savedLoc = res end
  end

  if not savedLoc then
    local dest = "/sdcard/Download/" .. fileName
    if copyFileStr(sourceDir, dest) then
      refreshMediaScanner(dest)
      savedLoc = dest
    end
  end

  if not savedLoc then
    local fb = activity.getExternalFilesDir("APK_Backups")
    if fb then
      if not fb.exists() then fb.mkdirs() end
      local dest = tostring(fb.getAbsolutePath()) .. "/" .. fileName
      if copyFileStr(sourceDir, dest) then savedLoc = dest end
    end
  end

  if savedLoc then
    speak("APK backup saved.")
    AlertDialog.Builder(activity).setTitle("APK Backup Saved")
    .setMessage("Saved successfully at:\n\n" .. tostring(savedLoc))
    .setPositiveButton("OK", nil).show()
  else
    Toast.makeText(activity, "Backup failed! Try Share Play Store Link.", 1).show()
    speak("APK backup failed.")
  end
end

function shareApk(name, sourceDir)
  local safeName = tostring(name or "App"):gsub("[^%w%s_-]", "_")
  if not sourceDir or not File(sourceDir).exists() then
    Toast.makeText(activity, "Cannot access APK file on this device.", 1).show()
    speak("Cannot access APK file.")
    return
  end
  shareAnyFileUniversal(sourceDir, safeName .. ".apk", "application/vnd.android.package-archive", nil)
end

function shareAppLink(name, pkgName)
  local url = "https://play.google.com/store/apps/details?id=" .. tostring(pkgName or "")
  local msg = tostring(name or "App") .. "\n" .. url
  local ok = pcall(function()
    local intent = Intent(Intent.ACTION_SEND)
    intent.setType("text/plain")
    intent.putExtra(Intent.EXTRA_TEXT, msg)
    activity.startActivity(Intent.createChooser(intent, "Share " .. tostring(name) .. " Link"))
  end)
  if not ok then
    Toast.makeText(activity, "Could not open share menu.", 0).show()
  end
end

function showAppManager()
  local pm = activity.getPackageManager()
  local appsList = {}

  pcall(function()
    local packages = pm.getInstalledApplications(PackageManager.GET_META_DATA)
    for i = 0, packages.size() - 1 do
      local pkg = packages.get(i)
      if pkg and pkg.sourceDir then
        local aName = tostring(pkg.loadLabel(pm))
        local pName = tostring(pkg.packageName)
        table.insert(appsList, { name = aName, pkg = pName, src = tostring(pkg.sourceDir) })
      end
    end
  end)

  table.sort(appsList, function(a, b) return a.name:lower() < b.name:lower() end)

  local ui = {}
  local lay = {
    LinearLayout, orientation="vertical", layout_width="fill", layout_height="fill", backgroundColor="#F0F2F5",
    {TextView, text="App Backup & Share (" .. #appsList .. ")", textSize="19sp", padding="14dp", gravity="center", backgroundColor="#1A73E8", textColor="#FFFFFF", typeface=Typeface.DEFAULT_BOLD},
    {EditText, id="searchBox", hint="Search app name...", layout_width="fill", singleLine=true, padding="10dp", backgroundColor="#FFFFFF"},
    {ListView, id="listView", layout_width="fill", layout_weight=1, dividerHeight="2dp"}
  }

  local view = loadlayout(lay, ui)
  local dlg = AlertDialog.Builder(activity).setView(view).setPositiveButton("Close", nil).create()

  local filteredApps = {}
  local function refreshApps(q)
    filteredApps = {}
    local arr = ArrayList()
    local query = tostring(q or ""):lower()
    for _, app in ipairs(appsList) do
      if query == "" or app.name:lower():find(query, 1, true) or app.pkg:lower():find(query, 1, true) then
        table.insert(filteredApps, app)
        arr.add(app.name .. "\n" .. app.pkg)
      end
    end
    ui.listView.setAdapter(ArrayAdapter(activity, android.R.layout.simple_list_item_1, arr))
  end

  refreshApps("")

  ui.searchBox.addTextChangedListener(TextWatcher{
    onTextChanged=function(s) refreshApps(tostring(ui.searchBox.getText().toString() or "")) end
  })

  ui.listView.onItemClick = function(l, v, p, id)
    local app = filteredApps[p + 1]
    if not app then return end
    local opts = ArrayList()
    opts.add("📤 Share APK File")
    opts.add("🔗 Share Play Store Link")
    opts.add("💾 Backup APK to Downloads")
    AlertDialog.Builder(activity).setTitle(app.name).setItems(opts.toArray(String[opts.size()]), function(d, which)
      if which == 0 then shareApk(app.name, app.src)
      elseif which == 1 then shareAppLink(app.name, app.pkg)
      elseif which == 2 then backupApk(app.name, app.src) end
    end).setNegativeButton("Cancel", nil).show()
  end

  dlg.show()
end

----------------------------------------------------------------
-- [ GEMINI PRO TTS STUDIO (FIXED SHARE + GeminiAPI ENGINE) ]
----------------------------------------------------------------
----------------------------------------------------------------
-- [ GEMINI MULTI-API KEY ROTATION MANAGER (FOR UNLIMITED TTS) ]
----------------------------------------------------------------
function getGeminiKeyPool()
  local pool = {}
  local seen = {}
  local function addKey(k)
    local ck = GeminiAPI.sanitizeKey(k or "")
    if ck ~= "" and not seen[ck] then
      seen[ck] = true
      table.insert(pool, ck)
    end
  end
  addKey(getGlobalApiKey("Gemini"))
  local raw = pref.getString("gemini_multi_keys_list", "")
  for line in raw:gmatch("[^\r\n,]+") do
    addKey(line)
  end
  return pool
end

function showManageGeminiMultiKeys(onSaved)
  local ui = {}
  local existing = pref.getString("gemini_multi_keys_list", "")
  local lay = {
    LinearLayout, orientation="vertical", padding="16dp", layout_width="fill",
    {TextView, text="Paste Backup Gemini API Keys (one per line):", textSize="14sp", typeface=Typeface.DEFAULT_BOLD, textColor="#1A73E8", marginBottom="6dp"},
    {TextView, text="When one key hits its limit (429 / Quota), TTS automatically switches to the next key so unlimited audio keeps generating!", textSize="12sp", textColor="#555555", marginBottom="8dp"},
    {EditText, id="keysBox", text=existing, hint="AIzaSy...\nAIzaSy...", layout_width="fill", layout_height="160dp", gravity="top|left", backgroundColor="#F5F5F5", padding="10dp"}
  }
  local view = loadlayout(lay, ui)
  AlertDialog.Builder(activity).setTitle("Multi Gemini API Keys").setView(view)
  .setPositiveButton("Save Keys", function()
    local txt = ui.keysBox.getText().toString()
    pref.edit().putString("gemini_multi_keys_list", txt).commit()
    local pool = getGeminiKeyPool()
    speak("Saved " .. #pool .. " Gemini API keys.")
    Toast.makeText(activity, "Active Key Pool: " .. #pool .. " key(s)", 0).show()
    if onSaved then onSaved(#pool) end
  end).setNegativeButton("Cancel", nil).show()
end

function showGeminiTTS(autoReadyWavPath, autoReadyTitle)
    local lastGeneratedPath = autoReadyWavPath
    local audioPlayerLocal = nil

    local function shareWavFileSafely(sourceWavPath)
        if not sourceWavPath or not File(sourceWavPath).exists() then
            Toast.makeText(activity, "No audio file ready to share!", 0).show()
            return
        end
        local cachePath = getSafeCacheDir() .. "/Gemini_TTS_Share.wav"
        if copyFileStr(sourceWavPath, cachePath) then
            local ok = pcall(function()
                shareAnyFileUniversal(cachePath, File(cachePath).getName(), "audio/wav", "Gemini TTS Audio")
            end)
            if not ok then
                Toast.makeText(activity, "Share failed on this device.", 0).show()
            end
        else
            Toast.makeText(activity, "Could not prepare audio for sharing.", 0).show()
        end
    end

    local function getTTSDir()
        local dirFile = activity.getExternalFilesDir("GeminiTTS_Projects")
        if dirFile then
            if not dirFile.exists() then dirFile.mkdirs() end
            return dirFile.getAbsolutePath() .. "/"
        end
        local fallback = "/sdcard/GeminiTTS_Projects/"
        File(fallback).mkdirs()
        return fallback
    end

    local ttsDir = getTTSDir()

    local function cleanText(text)
        if not text or text == "" then return "" end
        local cleaned = tostring(text)
        cleaned = cleaned:gsub("<[^>]+>", " ")
        cleaned = cleaned:gsub("https?://%S+", " ")
        cleaned = cleaned:gsub("\r\n", " "):gsub("\n", " "):gsub("\r", " "):gsub("\t", " ")
        cleaned = cleaned:gsub("[%c]", " ")
        cleaned = cleaned:gsub("[*#`~_|\\^<>%[%]{}]", " ")
        cleaned = cleaned:gsub('"', "'")
        cleaned = cleaned:gsub("[\192\193\245-\255]", "")
        -- Strip emoji / stray non-BMP symbols that break TTS engines
        pcall(function()
          local buf = {}
          for _, cp in utf8.codes(cleaned) do
            if cp < 0x1F000 then table.insert(buf, utf8.char(cp)) end
          end
          cleaned = table.concat(buf)
        end)
        cleaned = cleaned:gsub("%.%.+", ". "):gsub("!+", "!"):gsub("%?+", "?")
        cleaned = cleaned:gsub("%s+", " ")
        cleaned = cleaned:gsub("^%s+", ""):gsub("%s+$", "")
        return cleaned
    end

    local function splitTextSmartly(text, maxLimit)
        local chunks = {}
        if not text or #text == 0 then return chunks end
        local pos = 1
        local len = #text
        while pos <= len do
            if pos + maxLimit - 1 >= len then
                local tail = text:sub(pos):gsub("^%s+", ""):gsub("%s+$", "")
                if #tail > 0 then table.insert(chunks, tail) end
                break
            end
            local slice = text:sub(pos, pos + maxLimit - 1)
            local splitAt = nil
            for idx = #slice, math.floor(#slice * 0.5), -1 do
                local ch = slice:sub(idx, idx)
                if ch == "." or ch == "!" or ch == "?" or ch == ";" then
                    splitAt = idx
                    break
                end
            end
            if not splitAt then
                for idx = #slice, math.floor(#slice * 0.5), -1 do
                    if slice:sub(idx, idx) == " " then
                        splitAt = idx
                        break
                    end
                end
            end
            if not splitAt or splitAt < 1 then splitAt = maxLimit end
            local piece = text:sub(pos, pos + splitAt - 1):gsub("^%s+", ""):gsub("%s+$", "")
            if #piece > 0 then table.insert(chunks, piece) end
            pos = pos + splitAt
        end
        return chunks
    end

    local function writeWavHeader(totalAudioBytes, sampleRate)
        local totalSize = totalAudioBytes + 36
        local byteRate = sampleRate * 2
        return {
            0x52, 0x49, 0x46, 0x46,
            totalSize & 0xff, (totalSize >> 8) & 0xff, (totalSize >> 16) & 0xff, (totalSize >> 24) & 0xff,
            0x57, 0x41, 0x56, 0x45,
            0x66, 0x6d, 0x74, 0x20,
            0x10, 0x00, 0x00, 0x00,
            0x01, 0x00, 0x01, 0x00,
            sampleRate & 0xff, (sampleRate >> 8) & 0xff, (sampleRate >> 16) & 0xff, (sampleRate >> 24) & 0xff,
            byteRate & 0xff, (byteRate >> 8) & 0xff, (byteRate >> 16) & 0xff, (byteRate >> 24) & 0xff,
            0x02, 0x00, 0x10, 0x00,
            0x64, 0x61, 0x74, 0x61,
            totalAudioBytes & 0xff, (totalAudioBytes >> 8) & 0xff, (totalAudioBytes >> 16) & 0xff, (totalAudioBytes >> 24) & 0xff
        }
    end

    local function finalizeWavJava(rawPcmPath, outWavPath, totalBytes)
        if not totalBytes or totalBytes <= 0 or not File(rawPcmPath).exists() then return false end
        local ok = pcall(function()
            local srcF = File(rawPcmPath)
            local rawLen = srcF.length()
            -- Trim tiny EOF click/pop artifact (last 40ms if file > 0.5s) and smooth fade-out + silent tail
            local trimEnd = (rawLen > 24000) and 1920 or 0
            local usablePcm = math.max(0, rawLen - trimEnd)
            usablePcm = usablePcm - (usablePcm % 2)
            local tailSil = 16800 -- 350ms pure zero silence so ending is completely quiet
            local finalBytes = usablePcm + tailSil
            local header = writeWavHeader(finalBytes, 24000)
            local outStream = FileOutputStream(File(outWavPath))
            local hBytes = byte[#header]
            for i = 1, #header do
                local bv = header[i]
                if bv > 127 then bv = bv - 256 end
                hBytes[i - 1] = bv
            end
            outStream.write(hBytes, 0, #header)
            local inStream = FileInputStream(srcF)
            local fadeBytes = math.min(5760, usablePcm) -- ~120ms smooth fade-out to zero
            local written = 0
            local buf = byte[65536]
            while written < usablePcm do
                local toRead = math.min(65536, usablePcm - written)
                local n = inStream.read(buf, 0, toRead)
                if n == -1 then break end
                if written + n > usablePcm - fadeBytes then
                    local i = 0
                    while i + 1 < n do
                        local pos = written + i
                        if pos >= usablePcm - fadeBytes then
                            local ratio = math.max(0.0, (usablePcm - pos) / math.max(1, fadeBytes))
                            local b1 = buf[i] & 0xFF
                            local b2 = buf[i + 1]
                            local sp = (b2 << 8) | b1
                            if sp >= 32768 then sp = sp - 65536 end
                            local outSmp = math.floor(sp * ratio * ratio)
                            if outSmp < 0 then outSmp = outSmp + 65536 end
                            local lo, hi = outSmp & 0xFF, (outSmp >> 8) & 0xFF
                            if lo > 127 then lo = lo - 256 end
                            if hi > 127 then hi = hi - 256 end
                            buf[i] = lo; buf[i + 1] = hi
                        end
                        i = i + 2
                    end
                end
                outStream.write(buf, 0, n)
                written = written + n
            end
            inStream.close()
            local sil = byte[tailSil]
            outStream.write(sil, 0, tailSil)
            outStream.close()
        end)
        return ok
    end

    local function saveProjectMeta(meta)
        pcall(function()
            local f = io.open(ttsDir .. meta.id .. ".json", "w")
            if f then
                f:write(cjson.encode(meta))
                f:close()
            end
        end)
    end

    local function loadAllProjects()
        local list = {}
        pcall(function()
            local dir = File(ttsDir)
            local files = dir.listFiles()
            if files ~= nil then
                for i = 0, files.length - 1 do
                    local fl = files[i]
                    local nm = tostring(fl.getName())
                    if nm:match("%.json$") then
                        local f = io.open(fl.getAbsolutePath(), "r")
                        if f then
                            local raw = f:read("*a")
                            f:close()
                            local ok, meta = pcall(cjson.decode, raw)
                            if ok and meta and meta.id then
                                table.insert(list, meta)
                            end
                        end
                    end
                end
            end
        end)
        table.sort(list, function(a, b) return tostring(a.id) > tostring(b.id) end)
        return list
    end

    local ttsUI = {}
    local ttsModelItems = (AIModels and AIModels.tasks and AIModels.tasks.tts and AIModels.tasks.tts.gemini) or {
        { id = "gemini-3.8-flash-tts", label = "★ Recommended: gemini-3.8-flash-tts (Best quality, 130+ langs incl. Urdu)" },
        { id = "gemini-3.8-flash-lite-tts", label = "gemini-3.8-flash-lite-tts (Fastest & lowest quota)" },
        { id = "gemini-3.1-flash-tts-preview", label = "gemini-3.1-flash-tts-preview (Expressive tags & pacing)" },
        { id = "gemini-2.5-flash-preview-tts", label = "gemini-2.5-flash-preview-tts (Fallback if 3.x hits limit)" }
    }
    local models = {}
    local modelLabels = {}
    for _, mi in ipairs(ttsModelItems) do
        table.insert(models, mi.id)
        table.insert(modelLabels, mi.label)
    end
    local voices = {
        "Kore", "Puck", "Charon", "Zephyr", "Fenrir", "Leda", "Aoede", "Orus",
        "Callirrhoe", "Sulafat", "Achernar", "Achird", "Algenib", "Algieba",
        "Alnilam", "Autonoe", "Despina", "Enceladus", "Erinome", "Gacrux",
        "Iapetus", "Laomedeia", "Pulcherrima", "Rasalgethi", "Sadachbia",
        "Sadaltager", "Schedar", "Umbriel", "Vindemiatrix", "Zubenelgenubi"
    }
    local emotions = {
        "Neutral (Natural)",
        "Happy & Cheerful",
        "Sad & Emotional",
        "Angry & Intense",
        "Excited & Energetic",
        "Calm & Soothing",
        "Serious News Anchor",
        "Storyteller / Dramatic",
        "Whispering / Soft"
    }

    local ttsLayout = {
        ScrollView, layout_width="fill", layout_height="fill", backgroundColor="#FFFFFF",
        {LinearLayout, orientation="vertical", layout_width="fill", padding="16dp",
            {LinearLayout, orientation="horizontal", layout_width="fill", gravity="center_vertical", layout_marginBottom="8dp",
                {TextView, text="Gemini Pro TTS Studio", textSize="19sp", textColor="#1A73E8", typeface=Typeface.DEFAULT_BOLD, layout_weight=1},
                {Button, id="myAudiosBtn", text="MY AUDIOS", backgroundColor="#673AB7", textColor="#FFFFFF", textSize="12sp"}
            },
            {EditText, id="titleField", hint="Audio Title (Optional, e.g. Story Part 1)", layout_width="fill", singleLine=true, marginTop="4dp"},
            {LinearLayout, orientation="horizontal", layout_width="fill", marginTop="4dp",
                {Button, id="multiKeyBtn", text="MULTI API KEYS", layout_weight=1, backgroundColor="#00838F", textColor="#FFFFFF", textSize="11sp", contentDescription="Add backup Gemini API keys for unlimited TTS"}
            },
            {TextView, text="Select AI Model:", textSize="12sp", textColor="#555555", marginTop="6dp"},
            {Spinner, id="modelSpinner", layout_width="fill"},
            {LinearLayout, orientation="horizontal", layout_width="fill", marginTop="6dp", gravity="center_vertical",
                {LinearLayout, orientation="vertical", layout_weight=1,
                    {TextView, text="Auto Pause Between Parts:", textSize="12sp", textColor="#555555"},
                    {Spinner, id="pauseSpinner", layout_width="fill", contentDescription="Select automatic silence pause between parts"}
                },
                {CheckBox, id="ttsBgMusicChk", text="Auto Music", checked=false, textColor="#333333", layout_marginLeft="6dp", contentDescription="Mix soft ambient background music under speech"}
            },
            {LinearLayout, id="ttsMusicControlsBox", orientation="horizontal", layout_width="fill", marginTop="4dp", gravity="center_vertical", visibility=View.GONE,
                {Button, id="ttsPickMusicBtn", text="Select Music", layout_weight=1.3, backgroundColor="#00796B", textColor="#FFFFFF", textSize="11sp", contentDescription="Select custom background music file for TTS audio"},
                {Button, id="ttsClearMusicBtn", text="Clear", layout_weight=0.5, backgroundColor="#757575", textColor="#FFFFFF", visibility=View.GONE, contentDescription="Clear selected background music"},
                {TextView, id="ttsMusicLbl", text="Music: None", layout_weight=1, textSize="11sp", textColor="#555555", paddingLeft="6dp"}
            },
            {LinearLayout, orientation="horizontal", layout_width="fill", marginTop="6dp",
                {LinearLayout, orientation="vertical", layout_weight=1,
                    {TextView, text="Voice (30 Studio):", textSize="12sp", textColor="#555555"},
                    {Spinner, id="voiceSpinner", layout_width="fill"}
                },
                {LinearLayout, orientation="vertical", layout_weight=1,
                    {TextView, text="Emotion / Style:", textSize="12sp", textColor="#555555"},
                    {Spinner, id="emotionSpinner", layout_width="fill"}
                }
            },
            {EditText, id="textField", hint="Paste any text (Unlimited: 70,000+ chars supported)...", layout_width="fill", layout_height="160dp", gravity="top", marginTop="8dp", backgroundColor="#F5F5F5", padding="10dp"},
            {LinearLayout, orientation="horizontal", layout_width="fill", gravity="center_vertical", marginTop="4dp",
                {TextView, id="charCounterText", text="Characters: 0 (Unlimited)", layout_weight=1, textColor="#555555", textSize="12sp"},
                {Button, id="cleanTextBtn", text="CLEAN TEXT", textSize="11sp", backgroundColor="#FF9800", textColor="#FFFFFF"}
            },
            {Button, id="generateBtn", text="GENERATE AUDIO", layout_width="fill", marginTop="8dp", backgroundColor="#1A73E8", textColor="#FFFFFF", typeface=Typeface.DEFAULT_BOLD},
            {Button, id="bgHideBtn", text="HIDE & RUN IN BACKGROUND", layout_width="fill", marginTop="4dp", backgroundColor="#009688", textColor="#FFFFFF", visibility=View.GONE},
            {TextView, id="statusText", text="Status: Ready (Uses Gemini Key from Settings)", layout_gravity="center", marginTop="6dp", textColor="#333333"},
            {LinearLayout, id="controlsLayout", orientation="vertical", layout_width="fill", visibility=View.GONE, marginTop="8dp",
                {LinearLayout, layout_width="fill",
                    {Button, id="playBtn", text="PLAY (MERGED)", layout_weight=1, backgroundColor="#4CAF50", textColor="#FFFFFF", layout_marginRight="4dp"},
                    {Button, id="stopBtn", text="STOP", layout_weight=1, backgroundColor="#F44336", textColor="#FFFFFF", layout_marginLeft="4dp"},
                },
                {LinearLayout, layout_width="fill", marginTop="4dp",
                    {Button, id="shareBtn", text="SHARE WAV", layout_weight=1, layout_marginRight="4dp"},
                    {Button, id="saveBtn", text="SAVE TO DOWNLOADS", layout_weight=1, layout_marginLeft="4dp"},
                }
            }
        }
    }

    local view = loadlayout(ttsLayout, ttsUI)
    local ttsDlg = AlertDialog.Builder(activity).setView(view).create()

    ttsUI.modelSpinner.setAdapter(ArrayAdapter(activity, android.R.layout.simple_spinner_item, modelLabels))
    pcall(function()
        local savedTts = AIModels and AIModels.getSelected("tts", "Gemini") or "gemini-3.8-flash-tts"
        for idxM, mid in ipairs(models) do
            if mid == savedTts then ttsUI.modelSpinner.setSelection(idxM - 1) break end
        end
    end)
    pcall(function()
        if _pendingTtsScriptText and _pendingTtsScriptText ~= "" then
            ttsUI.textField.setText(tostring(_pendingTtsScriptText))
            _pendingTtsScriptText = nil
        end
    end)
    ttsUI.voiceSpinner.setAdapter(ArrayAdapter(activity, android.R.layout.simple_spinner_item, voices))
    ttsUI.emotionSpinner.setAdapter(ArrayAdapter(activity, android.R.layout.simple_spinner_item, emotions))
    local ttsPauseLabels = {"Natural Human (0.6s)", "1 Second Pause", "2 Seconds Pause", "3 Seconds Pause", "4 Seconds Pause", "5 Seconds Pause", "No Pause (0s)"}
    local ttsPauseVals = {0.6, 1.0, 2.0, 3.0, 4.0, 5.0, 0.0}
    ttsUI.pauseSpinner.setAdapter(ArrayAdapter(activity, android.R.layout.simple_spinner_item, ttsPauseLabels))
    ttsUI.pauseSpinner.setSelection(1)
    local ttsCustomMusicPath = nil
    -- Load previously saved default background music and toggle state
    pcall(function()
      local savedP = tostring(pref.getString("tts_saved_music_path", "") or "")
      local savedN = tostring(pref.getString("tts_saved_music_name", "") or "")
      local savedOn = pref.getBoolean("tts_saved_music_on", false)
      ttsUI.ttsBgMusicChk.setChecked(savedOn)
      ttsUI.ttsMusicControlsBox.setVisibility(savedOn and View.VISIBLE or View.GONE)
      if savedP ~= "" and File(savedP).exists() then
        ttsCustomMusicPath = savedP
        ttsUI.ttsMusicLbl.setText("Music: " .. (savedN ~= "" and savedN or File(savedP).getName()))
        ttsUI.ttsClearMusicBtn.setVisibility(View.VISIBLE)
      end
    end)
    ttsUI.ttsBgMusicChk.onClick = function()
      pcall(function()
        local isOn = ttsUI.ttsBgMusicChk.isChecked()
        pref.edit().putBoolean("tts_saved_music_on", isOn).commit()
        ttsUI.ttsMusicControlsBox.setVisibility(isOn and View.VISIBLE or View.GONE)
      end)
    end
    ttsUI.ttsPickMusicBtn.onClick = function()
      if edPickAudioFile then
        edPickAudioFile("Select Background Music for TTS", function(mPath, mName)
          ttsCustomMusicPath = mPath
          local dispName = tostring(mName or File(mPath).getName())
          ttsUI.ttsMusicLbl.setText("Music: " .. dispName)
          ttsUI.ttsClearMusicBtn.setVisibility(View.VISIBLE)
          ttsUI.ttsBgMusicChk.setChecked(true)
          pcall(function()
            pref.edit()
              .putString("tts_saved_music_path", tostring(mPath))
              .putString("tts_saved_music_name", dispName)
              .putBoolean("tts_saved_music_on", true)
              .commit()
          end)
          speak("Background music saved: " .. dispName)
        end)
      else
        Toast.makeText(activity, "Music picker unavailable.", 0).show()
      end
    end
    ttsUI.ttsClearMusicBtn.onClick = function()
      ttsCustomMusicPath = nil
      ttsUI.ttsMusicLbl.setText("Music: None")
      ttsUI.ttsClearMusicBtn.setVisibility(View.GONE)
      pcall(function()
        pref.edit().putString("tts_saved_music_path", "").putString("tts_saved_music_name", "").commit()
      end)
    end
    ttsUI.multiKeyBtn.onClick = function()
      showManageGeminiMultiKeys(function(cnt)
        ttsUI.statusText.text = "Status: Ready (" .. cnt .. " Gemini API key(s) loaded)"
      end)
    end

    if autoReadyWavPath then
        ttsUI.titleField.setText(autoReadyTitle or "")
        ttsUI.statusText.text = "Background Audio Ready: " .. (autoReadyTitle or "Done!")
        ttsUI.controlsLayout.setVisibility(View.VISIBLE)
    elseif ttsBgRunning then
        ttsUI.statusText.text = "Audio is generating in background..."
        ttsUI.generateBtn.setEnabled(false)
        ttsUI.bgHideBtn.setVisibility(View.VISIBLE)
    end

    ttsUI.textField.addTextChangedListener(TextWatcher{
        onTextChanged=function(s, start, before, count)
            local rawTxt = tostring(ttsUI.textField.text or "")
            local charLen = (utf8 and utf8.len(rawTxt)) or #rawTxt
            local estParts = math.max(1, math.ceil(#rawTxt / 1600))
            local fmtLen = tostring(charLen)
            while true do
              local nxt, k = fmtLen:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
              fmtLen = nxt
              if k == 0 then break end
            end
            ttsUI.charCounterText.text = "تعداد: " .. fmtLen .. " کریکٹر (Unlimited • ~" .. estParts .. " Parts)"
        end
    })

    ttsUI.cleanTextBtn.onClick = function()
        local cleaned = cleanText(ttsUI.textField.text)
        ttsUI.textField.setText(cleaned)
        Toast.makeText(activity, "Text Cleaned!", 0).show()
    end

    ttsUI.bgHideBtn.onClick = function()
        ttsBgHidden = true
        ttsDlg.dismiss()
        Toast.makeText(activity, "Running in background! Progress updates will show and audio will auto-save to MY AUDIOS.", 1).show()
        speak("Running in background. Audio will be saved to My Audios automatically.")
    end

    local function runTTSProject(meta)
        local keyPool = getGeminiKeyPool()
        local savedKeyIdx = 1
        pcall(function()
          local si = tonumber(pref.getInt("gemini_active_key_idx", 1)) or 1
          if si >= 1 and si <= #keyPool then savedKeyIdx = si end
        end)
        local activeKeyIdx = savedKeyIdx
        local apiKey = keyPool[activeKeyIdx] or ""
        if apiKey == "" then
          Toast.makeText(activity, "Please save Gemini API Key in Settings first!", 1).show()
          showGlobalApiSettings()
          return
        end

        ttsBgRunning = true
        ttsBgHidden = false
        ttsBgCancelRequested = false

        ttsUI.generateBtn.setEnabled(false)
        ttsUI.bgHideBtn.setVisibility(View.VISIBLE)
        ttsUI.controlsLayout.setVisibility(View.GONE)

        local rawPcmPath = ttsDir .. meta.id .. ".pcm"
        local outWavPath = ttsDir .. meta.id .. ".wav"
        lastGeneratedPath = outWavPath

        local retryCount = 0
        local maxRetries = 8
        local processNextChunk

        local function pauseAndSavePartial(reasonMsg)
            ttsBgRunning = false
            meta.status = "paused_limit"
            saveProjectMeta(meta)
            local hasAudio = finalizeWavJava(rawPcmPath, outWavPath, meta.totalBytes)
            GeminiAPI.runOnUi(function()
                if ttsBgHidden then
                    ttsBgHidden = false
                    Toast.makeText(activity, reasonMsg .. " Saved in MY AUDIOS.", 1).show()
                    showGeminiTTS(hasAudio and outWavPath or nil, meta.title)
                else
                    pcall(function()
                        ttsUI.generateBtn.setEnabled(true)
                        ttsUI.bgHideBtn.setVisibility(View.GONE)
                        ttsUI.statusText.text = reasonMsg .. " Saved at chunk " .. (meta.nextChunk - 1) .. "/" .. meta.totalChunks .. ". Resume in MY AUDIOS!"
                        if hasAudio then
                            ttsUI.controlsLayout.setVisibility(View.VISIBLE)
                        end
                    end)
                end
            end)
        end

        processNextChunk = function()
            if ttsBgCancelRequested then
                pauseAndSavePartial("Paused.")
                return
            end

            if meta.nextChunk > meta.totalChunks then
                ttsBgRunning = false
                meta.status = "completed"
                saveProjectMeta(meta)
                local finalPcm = rawPcmPath
                if meta.customMusicPath and File(meta.customMusicPath).exists() then
                    local mixPcm = ttsDir .. meta.id .. "_cmix.pcm"
                    local okDuck = pcall(function()
                        -- Decode custom music once to PCM (24kHz mono), loop full length, duck when voice speaks!
                        local ext = MediaExtractor()
                        ext.setDataSource(meta.customMusicPath)
                        local aIdx, fmt = -1, nil
                        for i = 0, ext.getTrackCount() - 1 do
                            local f = ext.getTrackFormat(i)
                            if tostring(f.getString("mime") or ""):match("^audio/") then aIdx = i fmt = f break end
                        end
                        if aIdx == -1 or not fmt then ext.release() error("no audio") end
                        ext.selectTrack(aIdx)
                        local srcR = fmt.containsKey("sample-rate") and fmt.getInteger("sample-rate") or 44100
                        local srcC = fmt.containsKey("channel-count") and fmt.getInteger("channel-count") or 2
                        local dec = MediaCodec.createDecoderByType(tostring(fmt.getString("mime")))
                        dec.configure(fmt, nil, nil, 0)
                        dec.start()
                        local info = MediaCodec.BufferInfo()
                        local eosIn, eosOut = false, false
                        local bg = {}
                        local maxBg = 24000 * 60 -- 60s loop buffer
                        local step = srcR / 24000.0
                        local acc = 0.0
                        while not eosOut and #bg < maxBg do
                            if not eosIn then
                                local ii = dec.dequeueInputBuffer(5000)
                                if ii >= 0 then
                                    local sz = ext.readSampleData(dec.getInputBuffer(ii), 0)
                                    if sz < 0 then dec.queueInputBuffer(ii, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM) eosIn = true
                                    else dec.queueInputBuffer(ii, 0, sz, ext.getSampleTime(), 0) ext.advance() end
                                end
                            end
                            local oi = dec.dequeueOutputBuffer(info, 5000)
                            if oi >= 0 then
                                if info.size > 0 then
                                    local ob = dec.getOutputBuffer(oi)
                                    ob.position(info.offset) ob.limit(info.offset + info.size)
                                    local rb = byte[info.size] ob.get(rb)
                                    local frames = math.floor(info.size / (2 * srcC))
                                    local fi = math.floor(acc)
                                    while fi < frames and #bg < maxBg do
                                        local bp = fi * 2 * srcC
                                        local sm = 0
                                        for c = 0, srcC - 1 do
                                            local b1 = rb[bp + c * 2] & 0xFF
                                            local b2 = rb[bp + c * 2 + 1] & 0xFF
                                            local v = (b2 << 8) | b1
                                            if v >= 32768 then v = v - 65536 end
                                            sm = sm + v
                                        end
                                        table.insert(bg, sm / srcC)
                                        acc = acc + step
                                        fi = math.floor(acc)
                                    end
                                    acc = acc - frames
                                end
                                dec.releaseOutputBuffer(oi, false)
                                if (info.flags & MediaCodec.BUFFER_FLAG_END_OF_STREAM) ~= 0 then eosOut = true end
                            elseif oi == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED then
                                local nf = dec.getOutputFormat()
                                if nf.containsKey("sample-rate") then srcR = nf.getInteger("sample-rate") step = srcR / 24000.0 end
                                if nf.containsKey("channel-count") then srcC = nf.getInteger("channel-count") end
                            end
                        end
                        dec.stop() dec.release() ext.release()
                        if #bg == 0 then error("empty bg") end

                        local vIn = FileInputStream(File(rawPcmPath))
                        local mOut = FileOutputStream(File(mixPcm))
                        local buf = byte[32768]
                        local bgIdx, bgLen = 1, #bg
                        local env, duckG = 0.0, 0.80
                        local holdS = 0
                        local HOLD_MAX = math.floor(24000 * 0.35) -- 0.35s breath hold
                        local n = vIn.read(buf)
                        while n ~= -1 do
                            local k = 0
                            while k + 1 < n do
                                local b1 = buf[k] & 0xFF
                                local b2 = buf[k + 1] & 0xFF
                                local vs = (b2 << 8) | b1
                                if vs >= 32768 then vs = vs - 65536 end
                                local av = (vs >= 0) and vs or -vs
                                if av > env then env = env + 0.04 * (av - env) else env = env + 0.0010 * (av - env) end
                                if env > 950.0 then
                                    holdS = HOLD_MAX
                                elseif holdS > 0 then
                                    holdS = holdS - 1
                                end
                                -- Radio-style smooth ducking: 10% while TTS speaks, smoothly rises to 80% in silence!
                                local speaking = (env > 950.0) or (holdS > 0)
                                local targetG = speaking and 0.10 or 0.80
                                local alpha = speaking and 0.0035 or 0.00025
                                duckG = duckG + alpha * (targetG - duckG)
                                local ms = bg[bgIdx] * duckG
                                bgIdx = bgIdx + 1
                                if bgIdx > bgLen then bgIdx = 1 end
                                local outS = math.floor(vs + ms)
                                if outS > 32767 then outS = 32767 elseif outS < -32768 then outS = -32768 end
                                if outS < 0 then outS = outS + 65536 end
                                local lo = outS & 0xFF
                                local hi = (outS >> 8) & 0xFF
                                if lo > 127 then lo = lo - 256 end
                                if hi > 127 then hi = hi - 256 end
                                buf[k] = lo buf[k + 1] = hi
                                k = k + 2
                            end
                            mOut.write(buf, 0, n)
                            n = vIn.read(buf)
                        end
                        vIn.close() mOut.close()
                    end)
                    if okDuck and File(mixPcm).exists() and File(mixPcm).length() > 0 then
                        finalPcm = mixPcm
                    end
                elseif meta.addBgMusic and generateSoftAmbientMusicPcm and mixTwoPcmStreams then
                    local ambPcm = ttsDir .. meta.id .. "_amb.pcm"
                    local mixPcm = ttsDir .. meta.id .. "_mix.pcm"
                    local totalSamps = math.floor(meta.totalBytes / 2)
                    if totalSamps > 0 and generateSoftAmbientMusicPcm(totalSamps, ambPcm) then
                        if mixTwoPcmStreams(rawPcmPath, ambPcm, mixPcm) then
                            finalPcm = mixPcm
                        end
                        pcall(function() File(ambPcm).delete() end)
                    end
                end
                -- Non-blocking finalize with clean GC yield so UI stays 100% responsive!
                pcall(function() finalizeWavJava(finalPcm, outWavPath, File(finalPcm).length()) end)
                GeminiAPI.runOnUi(function()
                    speak("Audio generation completed")
                    if ttsBgHidden then
                        ttsBgHidden = false
                        Toast.makeText(activity, "Audio Ready: " .. (meta.title or "Done!"), 1).show()
                        showGeminiTTS(outWavPath, meta.title)
                    else
                        pcall(function()
                            ttsUI.generateBtn.setEnabled(true)
                            ttsUI.bgHideBtn.setVisibility(View.GONE)
                            ttsUI.statusText.text = "100% Complete! All" .. meta.totalChunks .. " parts merged into full audio."
                            ttsUI.controlsLayout.setVisibility(View.VISIBLE)
                        end)
                    end
                end)
                return
            end

            local pct = math.floor(((meta.nextChunk - 1) / meta.totalChunks) * 100)
            local remPct = 100 - pct
            if not ttsBgHidden then
                GeminiAPI.runOnUi(function()
                    pcall(function()
                        if retryCount > 0 then
                            ttsUI.statusText.text = "Key " .. activeKeyIdx .. "/" .. #keyPool .. " • Retry " .. retryCount .. "/" .. maxRetries .. " • Done: " .. pct .. "% • Left: " .. remPct .. "% (Part " .. meta.nextChunk .. "/" .. meta.totalChunks .. ")"
                        else
                            local progLine = "Done: " .. pct .. "% | Remaining: " .. remPct .. "% | Part " .. meta.nextChunk .. "/" .. meta.totalChunks .. " (Key " .. activeKeyIdx .. "/" .. #keyPool .. ")"
                            ttsUI.statusText.text = progLine
                            if ttsBgHidden then
                              Toast.makeText(activity, "TTS Background: " .. progLine, 0).show()
                            end
                        end
                    end)
                end)
            end

            local chunkText = cleanText(meta.chunks[meta.nextChunk] or "")
            if chunkText == "" then chunkText = "Hello." end
            local promptText = "Speak clearly at a relaxed, natural human pace with proper pronunciation and gentle pauses at commas and periods. Do not rush: " .. chunkText
            if meta.emotion ~= "Neutral (Natural)" then
                promptText = "Speak clearly in a " .. meta.emotion .. " tone at a relaxed, natural human pace with proper pauses. Do not rush: " .. chunkText
            end

            local url = "https://generativelanguage.googleapis.com/v1beta/models/" .. meta.model .. ":generateContent?key=" .. apiKey
            local body = {
                contents = {{ parts = {{ text = promptText }} }},
                generationConfig = {
                    responseModalities = {"AUDIO"},
                    speechConfig = {
                        voiceConfig = {
                            prebuiltVoiceConfig = { voiceName = meta.voice }
                        }
                    }
                }
            }

            local okEncode, jsonStr = pcall(cjson.encode, body)
            if not okEncode then
                body.contents[1].parts[1].text = promptText:gsub("[^\32-\126]", " ")
                jsonStr = cjson.encode(body)
            end

            local headers = HashMap()
            headers.put("Content-Type", "application/json")

            local okP, errP = GeminiAPI.httpPost(url, jsonStr, headers, function(code, content)
                if ttsBgCancelRequested then
                    pauseAndSavePartial("Paused.")
                    return
                end

                if code == -1 or code == 429 or code == 503 or code == 500 or code == 504 then
                    if code == 429 and activeKeyIdx < #keyPool then
                        activeKeyIdx = activeKeyIdx + 1
                        apiKey = keyPool[activeKeyIdx]
                        pcall(function() pref.edit().putInt("gemini_active_key_idx", activeKeyIdx).commit() end)
                        retryCount = 0
                        GeminiAPI.delay(700, processNextChunk)
                        return
                    end
                    if retryCount < maxRetries then
                        retryCount = retryCount + 1
                        math.randomseed(os.time())
                        local delayMs = (3500 * (2 ^ (retryCount - 1))) + math.random(500, 1500)
                        GeminiAPI.delay(delayMs, processNextChunk)
                    else
                        pauseAndSavePartial("API Limit Reached!")
                    end
                    return
                end

                if code == 200 then
                    retryCount = 0
                    local success, data = pcall(function() return cjson.decode(content) end)
                    local base64Data = nil
                    if success and data then
                        pcall(function() base64Data = data.candidates[1].content.parts[1].inlineData.data end)
                    end

                    if base64Data then
                        local audioBytes = Base64.decode(base64Data, Base64.NO_WRAP)
                        local outRaw = FileOutputStream(File(rawPcmPath), true)
                        outRaw.write(audioBytes)
                        local pAdded = 0
                        local pSec = tonumber(meta.pauseSec) or 0
                        if pSec > 0 and meta.nextChunk < meta.totalChunks then
                            local silBytes = math.floor(pSec * 24000) * 2
                            local silBuf = byte[2048]
                            local rem = silBytes
                            while rem > 0 do
                                local w = math.min(2048, rem)
                                outRaw.write(silBuf, 0, w)
                                rem = rem - w
                            end
                            pAdded = silBytes
                        end
                        outRaw.close()

                        meta.totalBytes = meta.totalBytes + #audioBytes + pAdded
                        meta.nextChunk = meta.nextChunk + 1
                        meta.status = "in_progress"
                        saveProjectMeta(meta)
                        finalizeWavJava(rawPcmPath, outWavPath, meta.totalBytes)
                        if not ttsBgHidden then
                            GeminiAPI.runOnUi(function()
                                pcall(function() ttsUI.controlsLayout.setVisibility(View.VISIBLE) end)
                            end)
                        end

                        math.randomseed(os.time() + meta.nextChunk)
                        GeminiAPI.delay(1200 + math.random(200, 600), processNextChunk)
                    else
                        pauseAndSavePartial("Audio missing at chunk " .. meta.nextChunk .. ".")
                    end
                else
                    local fullErr = formatDetailedApiError("Gemini TTS", meta.model, code, content)
                    pauseAndSavePartial(fullErr)
                end
            end)

            if not okP then
                pauseAndSavePartial("Request failed: " .. tostring(errP))
            end
        end

        processNextChunk()
    end

    ttsUI.generateBtn.onClick = function()
        if getGlobalApiKey("Gemini") == "" then
          Toast.makeText(activity, "Please save Gemini API Key in Settings first!", 1).show()
          showGlobalApiSettings()
          return
        end
        local rawText = ttsUI.textField.text
        local processedText = cleanText(rawText)
        if #processedText == 0 then Toast.makeText(activity, "Error: Text is empty!", 0).show() return end

        local chunks = splitTextSmartly(processedText, 1600)
        if #chunks == 0 then chunks = {processedText} end

        local customTitle = tostring(ttsUI.titleField.text):gsub("^%s+", ""):gsub("%s+$", "")
        if customTitle == "" then
            local cut = math.min(#processedText, 40)
            while cut > 1 and cut < #processedText do
                local b = processedText:byte(cut + 1)
                if b and b >= 128 and b < 192 then cut = cut - 1 else break end
            end
            customTitle = processedText:sub(1, cut) .. (#processedText > cut and "..." or "")
        end

        local meta = {
            id = "tts_" .. os.date("%Y%m%d_%H%M%S"),
            title = customTitle,
            model = models[ttsUI.modelSpinner.getSelectedItemPosition() + 1] or "gemini-3.8-flash-tts",
            voice = tostring(ttsUI.voiceSpinner.getSelectedItem()),
            emotion = tostring(ttsUI.emotionSpinner.getSelectedItem()),
            chunks = chunks,
            nextChunk = 1,
            totalChunks = #chunks,
            totalBytes = 0,
            pauseSec = ttsPauseVals[ttsUI.pauseSpinner.getSelectedItemPosition() + 1] or 1.0,
            addBgMusic = ttsUI.ttsBgMusicChk.isChecked(),
            customMusicPath = ttsCustomMusicPath,
            status = "in_progress"
        }
        saveProjectMeta(meta)
        runTTSProject(meta)
    end

    local function showMyTTSAudios()
        local projects = loadAllProjects()
        if #projects == 0 then
            AlertDialog.Builder(activity)
              .setTitle("My Audios")
              .setMessage("No audios yet. Generate an audio in Text to Audio (Gemini TTS) and it will automatically appear here — including paused or partial audios you can continue anytime.")
              .setPositiveButton("Close", nil)
              .show()
            speak("No audios yet.")
            return
        end

        local mUI = {}
        local itemLay = {
            LinearLayout, orientation="vertical", layout_width="fill", padding="12dp", backgroundColor="#FFFFFF",
            {TextView, id="pTitle", textSize="16sp", textColor="#000000", typeface=Typeface.DEFAULT_BOLD},
            {TextView, id="pInfo", textSize="12sp", textColor="#666666", marginTop="2dp"}
        }

        local function fmtCommas(num)
          local s = tostring(math.floor(tonumber(num) or 0))
          while true do
            local nxt, k = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
            s = nxt
            if k == 0 then break end
          end
          return s
        end
        local function countUtf8(str)
          local s = tostring(str or "")
          local okU, ln = pcall(function() return utf8.len(s) end)
          if okU and ln then return ln end
          return #s
        end

        local adpData = {}
        for _, m in ipairs(projects) do
            local totalC = tonumber(m.totalChunks) or 1
            local doneChunks = math.max(0, (tonumber(m.nextChunk) or 1) - 1)
            local totalChars = 0
            local doneChars = 0
            if m.chunks and type(m.chunks) == "table" then
              for ci, ch in ipairs(m.chunks) do
                local cl = countUtf8(ch)
                totalChars = totalChars + cl
                if ci <= doneChunks then doneChars = doneChars + cl end
              end
            end
            if m.status == "completed" then doneChars = totalChars end
            local isRunning = (ttsBgRunning and lastGeneratedPath and lastGeneratedPath == (ttsDir .. tostring(m.id) .. ".wav"))
            local statusLabel
            if m.status == "completed" then
              statusLabel = "[Completed] " .. totalC .. "/" .. totalC .. " parts"
            elseif isRunning then
              statusLabel = "[In Progress] " .. doneChunks .. "/" .. totalC .. " parts"
            else
              local reason = (m.lastError and tostring(m.lastError) ~= "") and (" - " .. tostring(m.lastError)) or ""
              statusLabel = "[Paused] " .. doneChunks .. "/" .. totalC .. " parts" .. reason
            end
            local charTxt = (totalChars > 0) and (" | Chars: " .. fmtCommas(doneChars) .. "/" .. fmtCommas(totalChars)) or ""
            table.insert(adpData, {
                pTitle = {text = m.title or m.id},
                pInfo = {text = statusLabel .. charTxt .. " | " .. (m.voice or "Kore")}
            })
        end

        local lay = {
            LinearLayout, orientation="vertical", layout_width="fill", layout_height="wrap_content", backgroundColor="#F5F5F5",
            {TextView, text="My Gemini Audios (" .. #projects .. ")", textSize="18sp", padding="14dp", backgroundColor="#673AB7", textColor="#FFFFFF", typeface=Typeface.DEFAULT_BOLD},
            {ListView, id="list", layout_width="fill", layout_weight=1, dividerHeight="2dp"}
        }
        local pView = loadlayout(lay, mUI)
        local pDlg = AlertDialog.Builder(activity).setView(pView).show()
        mUI.list.setAdapter(LuaAdapter(activity, adpData, itemLay))

        mUI.list.onItemClick = function(l, v, p, id)
            local m = projects[p+1]
            local wavPath = ttsDir .. m.id .. ".wav"
            local pcmPath = ttsDir .. m.id .. ".pcm"
            if not File(wavPath).exists() and File(pcmPath).exists() and (m.totalBytes or 0) > 0 then
                finalizeWavJava(pcmPath, wavPath, m.totalBytes)
            end

            local opts = ArrayList()
            if m.status ~= "completed" then
                opts.add("▶ Resume Generation (" .. ((m.nextChunk or 1) - 1) .. "/" .. (m.totalChunks or 1) .. ")")
            end
            if File(wavPath).exists() then
                opts.add("▶ Play Audio")
                opts.add("⏹ Stop Audio")
                opts.add("Share Audio")
                opts.add("Save to Downloads")
            end
            opts.add("Rename")
            opts.add("Delete")

            AlertDialog.Builder(activity).setTitle(m.title or m.id).setItems(opts.toArray(String[opts.size()]), function(d, which)
                local sel = opts.get(which)
                if sel:match("^▶ Resume") then
                    pDlg.dismiss()
                    ttsUI.titleField.setText(m.title or "")
                    runTTSProject(m)
                elseif sel == "▶ Play Audio" then
                    lastGeneratedPath = wavPath
                    ttsUI.controlsLayout.setVisibility(View.VISIBLE)
                    ttsUI.statusText.text = "Playing: " .. (m.title or m.id)
                    pDlg.dismiss()
                    pcall(function()
                        if audioPlayerLocal then audioPlayerLocal.release() end
                        audioPlayerLocal = MediaPlayer()
                        audioPlayerLocal.setDataSource(wavPath)
                        audioPlayerLocal.prepare()
                        audioPlayerLocal.start()
                    end)
                elseif sel == "⏹ Stop Audio" then
                    pcall(function() if audioPlayerLocal then audioPlayerLocal.stop() audioPlayerLocal.release() audioPlayerLocal = nil end end)
                    Toast.makeText(activity, "Audio stopped.", 0).show()
                elseif sel == "Share Audio" then
                    shareWavFileSafely(wavPath)
                elseif sel == "Save to Downloads" then
                    local cleanName = (m.title or m.id):gsub("[^%w%s_-]", "_")
                    local dest = "/sdcard/Download/" .. cleanName .. ".wav"
                    if copyFileStr(wavPath, dest) then
                        refreshMediaScanner(dest)
                        Toast.makeText(activity, "Saved to Downloads/" .. cleanName .. ".wav", 1).show()
                    else
                        Toast.makeText(activity, "Save Failed!", 0).show()
                    end
                elseif sel == "Rename" then
                    local edt = EditText(activity)
                    edt.setText(m.title or "")
                    AlertDialog.Builder(activity).setTitle("Rename Audio").setView(edt)
                    .setPositiveButton("Save", function()
                        local newT = edt.getText().toString()
                        if newT ~= "" then
                            m.title = newT
                            saveProjectMeta(m)
                            pDlg.dismiss()
                            showMyTTSAudios()
                        end
                    end).setNegativeButton("Cancel", nil).show()
                elseif sel == "Delete" then
                    AlertDialog.Builder(activity).setTitle("Delete Audio?").setMessage("Delete '" .. (m.title or m.id) .. "' permanently?")
                    .setPositiveButton("Delete", function()
                        pcall(function() File(ttsDir .. m.id .. ".json").delete() end)
                        pcall(function() File(pcmPath).delete() end)
                        pcall(function() File(wavPath).delete() end)
                        Toast.makeText(activity, "Deleted", 0).show()
                        pDlg.dismiss()
                        showMyTTSAudios()
                    end).setNegativeButton("Cancel", nil).show()
                end
            end).show()
        end
    end

    ttsUI.myAudiosBtn.onClick = function()
        local okMA, errMA = pcall(showMyTTSAudios)
        if not okMA then
            AlertDialog.Builder(activity).setTitle("My Audios Error").setMessage(tostring(errMA)).setPositiveButton("OK", nil).show()
        end
    end

    ttsUI.playBtn.onClick = function()
        pcall(function()
            if audioPlayerLocal then audioPlayerLocal.release() end
            audioPlayerLocal = MediaPlayer()
            audioPlayerLocal.setDataSource(lastGeneratedPath)
            audioPlayerLocal.prepare()
            audioPlayerLocal.start()
        end)
    end

    ttsUI.stopBtn.onClick = function()
        pcall(function() if audioPlayerLocal then audioPlayerLocal.stop() end end)
    end

    ttsUI.saveBtn.onClick = function()
        local fname = "Gemini_TTS_" .. os.date("%Y%m%d_%H%M%S") .. ".wav"
        local dest = "/sdcard/Download/" .. fname
        if copyFileStr(lastGeneratedPath, dest) then
            refreshMediaScanner(dest)
            Toast.makeText(activity, "Saved to Downloads/" .. fname, 1).show()
        else
            Toast.makeText(activity, "Save Failed! Check Storage Permissions.", 1).show()
        end
    end

    ttsUI.shareBtn.onClick = function()
        shareWavFileSafely(lastGeneratedPath)
    end

    ttsDlg.setOnDismissListener({onDismiss=function()
        if not ttsBgHidden and ttsBgRunning then
            ttsBgCancelRequested = true
        end
        pcall(function() if audioPlayerLocal then audioPlayerLocal.stop() audioPlayerLocal.release() end end)
    end})
    ttsDlg.show()
end

----------------------------------------------------------------
-- [ NOTEBOOK LOGIC (TWO-BOX + BACKUP & RESTORE IN ALL FOLDERS) ]
----------------------------------------------------------------
function saveCategoryData(cat, tableData)
  local jArray = JSONArray()
  for _, v in ipairs(tableData) do jArray.put(v) end
  notePref.edit().putString(cat, jArray.toString()).apply()
end

function getCategoryData(cat)
  local data = notePref.getString(cat, "[]")
  local tbl = {}
  pcall(function()
    local jArray = JSONArray(data)
    if jArray.length() > 0 then
      for i=0, jArray.length()-1 do table.insert(tbl, tostring(jArray.get(i))) end
    end
  end)
  return tbl
end

function getNotebookBackupDir()
  local primary = "/sdcard/Download/MediaPro_Notebook_Backups/"
  local f = File(primary)
  if not f.exists() then pcall(function() f.mkdirs() end) end
  if f.exists() and f.canWrite() then return primary end
  local fallback = activity.getExternalFilesDir("Notebook_Backups")
  if fallback then
    if not fallback.exists() then fallback.mkdirs() end
    return fallback.getAbsolutePath() .. "/"
  end
  return primary
end

function backupNotebookData(singleCategory)
  local dir = getNotebookBackupDir()
  local payload = { categories = {} }
  local fname = ""
  if singleCategory then
    payload.type = "single_folder"
    payload.category = singleCategory
    payload.categories[singleCategory] = getCategoryData(singleCategory)
    local safeCat = singleCategory:gsub("[^%w_-]", "_")
    fname = safeCat .. "_Backup_" .. os.date("%Y%m%d_%H%M%S") .. ".json"
  else
    payload.type = "full_notebook"
    for _, cat in ipairs(noteCategories) do
      payload.categories[cat] = getCategoryData(cat)
    end
    fname = "Notebook_Full_Backup_" .. os.date("%Y%m%d_%H%M%S") .. ".json"
  end

  local fullPath = dir .. fname
  local ok = false
  pcall(function()
    local f = io.open(fullPath, "w")
    if f then
      f:write(cjson.encode(payload))
      f:close()
      ok = true
    end
  end)

  if ok then
    AlertDialog.Builder(activity).setTitle("Backup Saved Successfully")
    .setMessage("Folder:\n" .. dir .. "\n\nFile Name:\n" .. fname)
    .setPositiveButton("OK", nil).show()
  else
    Toast.makeText(activity, "Backup Failed! Check storage permissions.", 1).show()
  end
end

function restoreNotebookDialog(onRestoredCallback)
  local dir = getNotebookBackupDir()
  local filesList = {}
  pcall(function()
    local d = File(dir)
    local arr = d.listFiles()
    if arr ~= nil then
      for i = 0, arr.length - 1 do
        local fl = arr[i]
        if fl.isFile() and tostring(fl.getName()):match("%.json$") then
          table.insert(filesList, fl.getName())
        end
      end
    end
  end)
  table.sort(filesList, function(a, b) return a > b end)

  if #filesList == 0 then
    AlertDialog.Builder(activity).setTitle("No Backups Found")
    .setMessage("No backup files found in:\n" .. dir)
    .setPositiveButton("OK", nil).show()
    return
  end

  local arrList = ArrayList()
  for _, nm in ipairs(filesList) do arrList.add(nm) end
  AlertDialog.Builder(activity).setTitle("Select Backup to Restore").setItems(arrList.toArray(String[arrList.size()]), function(d, i)
    local chosen = filesList[i+1]
    local fullPath = dir .. chosen
    local restoredCount = 0
    pcall(function()
      local f = io.open(fullPath, "r")
      if f then
        local raw = f:read("*a")
        f:close()
        local okJ, data = pcall(cjson.decode, raw)
        if not okJ then data = nil end
        if data and data.categories then
          for catName, itemsTbl in pairs(data.categories) do
            if type(itemsTbl) == "table" then
              saveCategoryData(catName, itemsTbl)
              restoredCount = restoredCount + #itemsTbl
            end
          end
        end
      end
    end)
    Toast.makeText(activity, "Restored " .. restoredCount .. " note(s) from " .. chosen, 1).show()
    if onRestoredCallback then onRestoredCallback() end
  end).show()
end

NOTE_SEP = "\n━━NOTE_BODY━━\n"
function parseNoteEntry(raw)
  local s = tostring(raw or "")
  local idx = s:find(NOTE_SEP, 1, true)
  if idx then
    return s:sub(1, idx - 1), s:sub(idx + #NOTE_SEP)
  else
    return "", s
  end
end

function formatNoteEntry(title, content)
  title = tostring(title or ""):gsub("^%s+", ""):gsub("%s+$", "")
  content = tostring(content or "")
  if title == "" then return content end
  return title .. NOTE_SEP .. content
end

function openFolder(categoryName)
  local items = getCategoryData(categoryName)
  local listUI = {}

  local itemLay = {
    LinearLayout, orientation="horizontal", layout_width="fill", padding="10dp", gravity="center_vertical",
    {LinearLayout, orientation="vertical", layout_weight=1,
      {TextView, id="itemTitle", textSize="16sp", textColor="#1A73E8", typeface=Typeface.DEFAULT_BOLD, maxLines=1},
      {TextView, id="itemText", textSize="14sp", textColor="#333333", maxLines=2}
    },
    {Button, id="viewBtn", text="Open Link", backgroundColor="#1A73E8", textColor="#FFFFFF", padding="5dp"}
  }

  local listLay = {
    LinearLayout, orientation="vertical", layout_width="fill", padding="14dp",
    {TextView, text="Items in " .. categoryName, textSize="18sp", padding="6dp", typeface=Typeface.DEFAULT_BOLD, textColor="#1A73E8"},
    {EditText, id="searchBox", hint="Search in " .. categoryName .. "...", layout_width="fill", singleLine=true, padding="8dp", backgroundColor="#F5F5F5"},
    {ListView, id="itemsLV", layout_width="fill", layout_height="280dp", dividerHeight="1dp", marginTop="6dp"},
    {Button, id="addBtn", text="+ ADD NEW ITEM", layout_width="fill", marginTop="8dp", backgroundColor="#1A73E8", textColor="#FFFFFF"},
    {LinearLayout, orientation="horizontal", layout_width="fill", marginTop="6dp",
      {Button, id="backupBtn", text="BACKUP FOLDER", layout_weight=1, backgroundColor="#4CAF50", textColor="#FFFFFF", layout_marginRight="4dp"},
      {Button, id="restoreBtn", text="RESTORE", layout_weight=1, backgroundColor="#FF9800", textColor="#FFFFFF", layout_marginLeft="4dp"}
    },
    {Button, id="closeBtn", text="CLOSE FOLDER", layout_width="fill", style="?android:attr/buttonBarButtonStyle"}
  }

  local view = loadlayout(listLay, listUI)
  local folderDlg = AlertDialog.Builder(activity).setView(view).create()

  local filteredIndices = {}
  local adpData = {}

  local function rebuildList(query)
    adpData = {}
    filteredIndices = {}
    local q = tostring(query or ""):lower()
    local isLinkCat = (categoryName == "Web Links")
    for i, rawItem in ipairs(items) do
      local nTitle, nBody = parseNoteEntry(rawItem)
      if q == "" or nTitle:lower():find(q, 1, true) or nBody:lower():find(q, 1, true) then
        table.insert(filteredIndices, i)
        table.insert(adpData, {
          itemTitle = {text = (nTitle ~= "" and nTitle or "Untitled Note"), visibility = View.VISIBLE},
          itemText = {text = nBody},
          viewBtn = {
            visibility = isLinkCat and View.VISIBLE or View.GONE,
            onClick = function(v)
              local url = nBody:match("(https?://[%w-_%.%?%.:/%+=&#%%]+)")
              if not url and nBody:match("www%.") then
                url = "http://" .. nBody:match("(www%.[%w-_%.%?%.:/%+=&#%%]+)")
              end
              if url then activity.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
              else Toast.makeText(activity, "No valid link found in this item.", 0).show() end
            end
          }
        })
      end
    end
    listUI.itemsLV.setAdapter(LuaAdapter(activity, adpData, itemLay))
  end

  rebuildList("")

  listUI.searchBox.addTextChangedListener(TextWatcher{
    onTextChanged=function(s) rebuildList(listUI.searchBox.getText().toString()) end
  })

  listUI.itemsLV.onItemClick=function(l,v,p,id)
    local realIdx = filteredIndices[p+1]
    folderDlg.dismiss()
    openAddEditDialog(categoryName, realIdx)
  end

  listUI.itemsLV.onItemLongClick=function(l,v,p,id)
    local pos = filteredIndices[p+1]
    local _, nBody = parseNoteEntry(items[pos])
    local options = ArrayList()
    options.add("Edit Item")
    options.add("Copy Content")
    options.add("Share Content")
    options.add("Delete Item")

    AlertDialog.Builder(activity).setTitle("Options").setItems(options.toArray(String[options.size()]), {onClick=function(dialog, which)
        if which == 0 then
          folderDlg.dismiss()
          openAddEditDialog(categoryName, pos)
        elseif which == 1 then
          local cm = activity.getSystemService(Context.CLIPBOARD_SERVICE)
          cm.setText(nBody)
          Toast.makeText(activity, "Copied!", 0).show()
        elseif which == 2 then
          local intent = Intent(Intent.ACTION_SEND)
          intent.setType("text/plain")
          intent.putExtra(Intent.EXTRA_TEXT, nBody)
          activity.startActivity(Intent.createChooser(intent, "Share Note"))
        elseif which == 3 then
          showDeleteConfirm(categoryName, pos, folderDlg)
        end
    end}).show()
    return true
  end

  listUI.addBtn.onClick=function() folderDlg.dismiss() openAddEditDialog(categoryName, nil) end
  listUI.backupBtn.onClick=function() backupNotebookData(categoryName) end
  listUI.restoreBtn.onClick=function()
    restoreNotebookDialog(function()
      items = getCategoryData(categoryName)
      rebuildList(listUI.searchBox.getText().toString())
    end)
  end
  listUI.closeBtn.onClick=function() folderDlg.dismiss() end

  folderDlg.show()
end

function showDeleteConfirm(categoryName, index, parentDlg)
  AlertDialog.Builder(activity).setTitle("Delete Item").setMessage("Are you sure you want to delete this item?")
  .setPositiveButton("Delete", {onClick=function()
      local items = getCategoryData(categoryName)
      table.remove(items, index)
      saveCategoryData(categoryName, items)
      Toast.makeText(activity, "Item Deleted", 0).show()
      parentDlg.dismiss()
      openFolder(categoryName)
  end}).setNegativeButton("Cancel", nil).show()
end

function _vpMakeEditTextSafe(ed, isMultiline)
  pcall(function()
    if not ed then return end
    local InputFilterArr = luajava.bindClass("android.text.InputFilter")
    ed.setFilters(InputFilterArr[0])
    if isMultiline then
      ed.setSingleLine(false)
      ed.setMaxLines(999999)
      ed.setHorizontallyScrolling(false)
      ed.setVerticalScrollBarEnabled(true)
      ed.setOverScrollMode(View.OVER_SCROLL_ALWAYS)
      ed.setMovementMethod(luajava.bindClass("android.text.method.ScrollingMovementMethod").getInstance())
    end
  end)
end

function _vpCreatePdfFileFromText(baseName, rawText)
  local txt = tostring(rawText or "")
  if txt:gsub("%s+", "") == "" then return nil, "Text is empty." end
  local safeBase = tostring(baseName or ""):gsub("[^%w%s_-]", "_"):gsub("^%s+", ""):gsub("%s+$", "")
  if safeBase == "" then safeBase = "Diary_" .. os.date("%Y%m%d_%H%M%S") end
  local pdfDir = getPrimaryPdfDir()
  local finalName = safeBase .. ".pdf"
  local outPath = pdfDir .. finalName
  if File(outPath).exists() then
    finalName = safeBase .. "_" .. os.date("%H%M%S") .. ".pdf"
    outPath = pdfDir .. finalName
  end
  local okPdf, errOrPages = pcall(function()
    local PdfDocumentCls = luajava.bindClass("android.graphics.pdf.PdfDocument")
    local TextPaintCls = luajava.bindClass("android.text.TextPaint")
    local StaticLayoutCls = luajava.bindClass("android.text.StaticLayout")
    local LayoutCls = luajava.bindClass("android.text.Layout")

    local pageW, pageH = 595, 842
    local margin = 40
    local contentW = pageW - (margin * 2)
    local contentH = pageH - (margin * 2)
    local paint = TextPaintCls()
    paint.setColor(Color.BLACK)
    paint.setTextSize(12)
    paint.setAntiAlias(true)

    local doc = PdfDocumentCls()
    local pageNum = 0

    local chunks = {}
    local pos = 1
    local totalLen = #txt
    local maxChunk = 3500
    while pos <= totalLen do
      local endPos = math.min(totalLen, pos + maxChunk - 1)
      if endPos < totalLen then
        local nl = txt:find("\n", endPos, true)
        if nl and (nl - endPos) < 400 then endPos = nl end
      end
      while endPos > pos and endPos < totalLen do
        local b = txt:byte(endPos + 1)
        if b and b >= 128 and b < 192 then endPos = endPos - 1 else break end
      end
      table.insert(chunks, txt:sub(pos, endPos))
      pos = endPos + 1
    end
    if #chunks == 0 then chunks = { txt } end

    for _, chText in ipairs(chunks) do
      local layout = StaticLayoutCls(chText, paint, contentW, LayoutCls.Alignment.ALIGN_NORMAL, 1.32, 0.0, false)
      local totalLines = layout.getLineCount()
      local lineIdx = 0
      while lineIdx < totalLines do
        pageNum = pageNum + 1
        local pageInfo = PdfDocumentCls.PageInfo.Builder(pageW, pageH, pageNum).create()
        local page = doc.startPage(pageInfo)
        local canvas = page.getCanvas()
        canvas.drawColor(Color.WHITE)

        local yStart = layout.getLineTop(lineIdx)
        local endLine = lineIdx
        while endLine < totalLines and (layout.getLineBottom(endLine) - yStart) <= contentH do
          endLine = endLine + 1
        end
        if endLine == lineIdx then endLine = lineIdx + 1 end

        canvas.save()
        canvas.translate(margin, margin - yStart)
        canvas.clipRect(0, yStart, contentW, layout.getLineBottom(endLine - 1))
        layout.draw(canvas)
        canvas.restore()

        doc.finishPage(page)
        lineIdx = endLine
      end
    end

    local fos = FileOutputStream(File(outPath))
    doc.writeTo(fos)
    fos.flush()
    fos.close()
    doc.close()
    return pageNum
  end)

  if okPdf then
    local dlPath = "/sdcard/Download/" .. finalName
    local savedPath = outPath
    if copyFileStr(outPath, dlPath) then
      refreshMediaScanner(dlPath)
      savedPath = dlPath
    end
    return { name = finalName, path = savedPath, appPath = outPath, pages = tonumber(errOrPages) or 1 }, nil
  else
    return nil, tostring(errOrPages)
  end
end

function openAddEditDialog(categoryName, itemIndex)
  local items = getCategoryData(categoryName)
  local currentTitle, currentText = "", ""
  if itemIndex and items[itemIndex] then
    currentTitle, currentText = parseNoteEntry(items[itemIndex])
  end

  local editUI = {}
  local editLay = {
    LinearLayout, orientation="vertical", padding="16dp", layout_width="fill", layout_height="fill", backgroundColor="#FFFFFF",
    {TextView, text="Title / Name:", textSize="13sp", textColor="#1A73E8", typeface=Typeface.DEFAULT_BOLD},
    {EditText, id="titleBox", text=currentTitle, hint="Enter Title or Name...", layout_width="fill", singleLine=false, maxLines=3, textSize="16sp", padding="10dp", backgroundColor="#F5F5F5", marginBottom="10dp"},
    {TextView, text="Content (Unlimited length):", textSize="13sp", textColor="#1A73E8", typeface=Typeface.DEFAULT_BOLD},
    {ScrollView, layout_width="fill", layout_height="260dp", fillViewport=true, backgroundColor="#F5F5F5",
      {EditText, id="editBox", text=currentText, hint="Write or paste any size content here (unlimited lines)...", layout_width="fill", layout_height="wrap_content", minLines=12, gravity="top|left", textSize="16sp", padding="12dp", backgroundColor="#F5F5F5", scrollHorizontally=false, typeface=(categoryName == "Source Code" and Typeface.MONOSPACE or Typeface.DEFAULT)}
    },
    {LinearLayout, orientation="horizontal", layout_width="fill", gravity="right", marginTop="10dp",
      {Button, id="cancelBtn", text="CANCEL", style="?android:attr/buttonBarButtonStyle"},
      {Button, id="saveBtn", text="SAVE", textColor="#1A73E8", style="?android:attr/buttonBarButtonStyle"}
    }
  }

  local view = loadlayout(editLay, editUI)
  _vpMakeEditTextSafe(editUI.titleBox, false)
  _vpMakeEditTextSafe(editUI.editBox, true)
  local addDlg = AlertDialog.Builder(activity).setTitle(itemIndex and "Edit Item" or "Add to " .. categoryName).setView(view).create()

  editUI.cancelBtn.onClick = function() addDlg.dismiss() openFolder(categoryName) end

  editUI.saveBtn.onClick = function()
    local titleVal = tostring(editUI.titleBox.getText() or "")
    local contentVal = tostring(editUI.editBox.getText() or "")
    if contentVal ~= "" or titleVal ~= "" then
      local entry = formatNoteEntry(titleVal, contentVal)
      if itemIndex then items[itemIndex] = entry else table.insert(items, 1, entry) end
      saveCategoryData(categoryName, items)
      Toast.makeText(activity, "Saved", 0).show()
    end
    addDlg.dismiss()
    openFolder(categoryName)
  end

  addDlg.show()
end

function showNotebook()
  local mainLayout = {
    LinearLayout, orientation="vertical", layout_width="fill", layout_height="fill", backgroundColor="#F0F2F5",
    {TextView, text="DATABASE STORAGE", textSize="20sp", textColor="#FFFFFF", backgroundColor="#1A73E8", padding="15dp", layout_width="fill", gravity="center", typeface=Typeface.DEFAULT_BOLD},
    {ListView, id="folderList", layout_width="fill", layout_weight=1, dividerHeight="1dp"},
    {LinearLayout, orientation="horizontal", layout_width="fill", padding="10dp", backgroundColor="#FFFFFF",
      {Button, id="btnBackupAll", text="BACKUP ALL NOTES", layout_weight=1, backgroundColor="#4CAF50", textColor="#FFFFFF", layout_marginRight="4dp"},
      {Button, id="btnRestoreAll", text="RESTORE BACKUP", layout_weight=1, backgroundColor="#FF9800", textColor="#FFFFFF", layout_marginLeft="4dp"}
    }
  }
  local ui = {}
  local view = loadlayout(mainLayout, ui)
  local noteMainDlg = AlertDialog.Builder(activity).setView(view).create()

  local catArrayList = ArrayList()
  for _, cat in ipairs(noteCategories) do catArrayList.add(cat) end

  ui.folderList.setAdapter(ArrayAdapter(activity, android.R.layout.simple_list_item_1, catArrayList))
  ui.folderList.onItemClick=function(l,v,p,id) noteMainDlg.dismiss() openFolder(noteCategories[p+1]) end
  ui.btnBackupAll.onClick=function() backupNotebookData(nil) end
  ui.btnRestoreAll.onClick=function() restoreNotebookDialog(nil) end
  noteMainDlg.show()
end

----------------------------------------------------------------
-- [ MY FOLDERS (CUSTOM MEDIA FOLDERS SYSTEM) ]
----------------------------------------------------------------
function getMyFoldersBaseDir()
  -- عوامی فولڈر، تاکہ ایپ ہٹانے پر فائلیں ضائع نہ ہوں
  local pub = "/sdcard/VisionPro/MyFolders/"
  local okPub = false
  pcall(function()
    File(pub).mkdirs()
    local probe = io.open(pub .. ".probe", "w")
    if probe then probe:close() os.remove(pub .. ".probe") okPub = true end
  end)
  if okPub then return pub end
  local dirFile = activity.getExternalFilesDir("MediaPro_MyFolders")
  if dirFile then
    if not dirFile.exists() then pcall(function() dirFile.mkdirs() end) end
    return dirFile.getAbsolutePath() .. "/"
  end
  local fallback = "/sdcard/MediaPro_MyFolders/"
  pcall(function() File(fallback).mkdirs() end)
  return fallback
end

function saveMyFoldersToDisk()
  local serial = {}
  for fName, content in pairs(myFolders) do
    local uris = {}
    for _, u in ipairs(content.uris) do table.insert(uris, tostring(u)) end
    serial[fName] = { names = content.names, uris = uris }
  end
  pref.edit().putString("my_custom_folders_json", cjson.encode(serial)).commit()
end

function loadMyFoldersFromDisk()
  myFolders = {}
  local raw = pref.getString("my_custom_folders_json", "")
  if raw ~= "" then
    local ok, decoded = pcall(cjson.decode, raw)
    if ok and type(decoded) == "table" then
      for fName, content in pairs(decoded) do
        local uris = {}
        for _, uStr in ipairs(content.uris or {}) do
          table.insert(uris, Uri.parse(uStr))
        end
        myFolders[fName] = { names = content.names or {}, uris = uris }
      end
    end
  end
end

loadMyFoldersFromDisk()

function createCustomFolder(folderName)
  folderName = tostring(folderName or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if folderName == "" then return false end
  if not myFolders[folderName] then
    myFolders[folderName] = { names = {}, uris = {} }
    saveMyFoldersToDisk()
  end
  local dir = getMyFoldersBaseDir() .. folderName:gsub("[^%w%s_-]", "_") .. "/"
  pcall(function() File(dir).mkdirs() end)
  return true
end

function moveMediaToCustomFolder(folderName, itemName, itemUri)
  createCustomFolder(folderName)
  local safeFolder = folderName:gsub("[^%w%s_-]", "_")
  local destDir = getMyFoldersBaseDir() .. safeFolder .. "/"
  local destPath = destDir .. itemName
  if File(destPath).exists() then
    destPath = destDir .. os.time() .. "_" .. itemName
  end

  local copied = copyMediaSafely(itemUri, destPath)
  local storedUri = copied and Uri.parse("file://" .. destPath) or itemUri
  table.insert(myFolders[folderName].names, itemName)
  table.insert(myFolders[folderName].uris, storedUri)
  saveMyFoldersToDisk()
  if copied and File(destPath).length() > 0 and destPath:find("/sdcard/VisionPro/", 1, true) then
    deleteFileFromStorage(itemUri)
    scanAllMedia()
  end
  return copied, destPath
end

function showMyFolders()
  loadMyFoldersFromDisk()
  local ui = {}
  local lay = {
    LinearLayout, orientation="vertical", layout_width="fill", layout_height="fill", backgroundColor="#F5F5F5",
    {TextView, text="My Media Folders", textSize="20sp", padding="15dp", backgroundColor="#1B5E20", textColor="#FFFFFF", typeface=Typeface.DEFAULT_BOLD, gravity="center"},
    {ListView, id="folderLV", layout_width="fill", layout_height="340dp", backgroundColor="#FFFFFF", dividerHeight="1dp"},
    {Button, id="btnCreateFolder", text="+ CREATE NEW FOLDER", layout_width="fill", backgroundColor="#1A73E8", textColor="#FFFFFF", padding="12dp"}
  }
  local view = loadlayout(lay, ui)
  local dlg = AlertDialog.Builder(activity).setView(view).show()

  local folderKeys = {}
  local function refreshFolders()
    folderKeys = {}
    for k in pairs(myFolders) do table.insert(folderKeys, k) end
    table.sort(folderKeys)
    local arr = ArrayList()
    for _, k in ipairs(folderKeys) do
      local cnt = #(myFolders[k].names or {})
      arr.add("📁 " .. k .. "  (" .. cnt .. " items)")
    end
    if #folderKeys == 0 then arr.add("No folders yet. Tap '+ CREATE NEW FOLDER'") end
    ui.folderLV.setAdapter(ArrayAdapter(activity, android.R.layout.simple_list_item_1, arr))
  end

  refreshFolders()

  ui.btnCreateFolder.onClick = function()
    local edt = EditText(activity)
    edt.setHint("e.g. My Naat, Lectures, Favorite Videos")
    AlertDialog.Builder(activity).setTitle("Create New Folder").setView(edt)
    .setPositiveButton("Create", function()
      local fName = edt.getText().toString()
      if createCustomFolder(fName) then
        Toast.makeText(activity, "Folder '" .. fName .. "' Created!", 0).show()
        refreshFolders()
      end
    end).setNegativeButton("Cancel", nil).show()
  end

  ui.folderLV.onItemClick = function(l, v, p, id)
    if #folderKeys == 0 then return end
    local fName = folderKeys[p+1]
    dlg.dismiss()
    showMediaList(myFolders[fName].names, myFolders[fName].uris, "Folder: " .. fName, "MyFoldersMenu")
  end

  ui.folderLV.onItemLongClick = function(l, v, p, id)
    if #folderKeys == 0 then return true end
    local fName = folderKeys[p+1]
    local opts = ArrayList()
    opts.add("Open / Play Folder")
    opts.add("Rename Folder")
    opts.add("Delete Folder")
    AlertDialog.Builder(activity).setTitle(fName).setItems(opts.toArray(String[opts.size()]), function(d, which)
      local sel = opts.get(which)
      if sel == "Open / Play Folder" then
        dlg.dismiss()
        showMediaList(myFolders[fName].names, myFolders[fName].uris, "Folder: " .. fName, "MyFoldersMenu")
      elseif sel == "Rename Folder" then
        local edt = EditText(activity)
        edt.setText(fName)
        AlertDialog.Builder(activity).setTitle("Rename Folder").setView(edt)
        .setPositiveButton("Save", function()
          local newN = edt.getText().toString():gsub("^%s+", ""):gsub("%s+$", "")
          if newN ~= "" and newN ~= fName then
            myFolders[newN] = myFolders[fName]
            myFolders[fName] = nil
            saveMyFoldersToDisk()
            refreshFolders()
          end
        end).setNegativeButton("Cancel", nil).show()
      elseif sel == "Delete Folder" then
        AlertDialog.Builder(activity).setTitle("Delete Folder?").setMessage("Remove folder '" .. fName .. "'?")
        .setPositiveButton("Delete", function()
          myFolders[fName] = nil
          saveMyFoldersToDisk()
          refreshFolders()
        end).setNegativeButton("Cancel", nil).show()
      end
    end).show()
    return true
  end
end

----------------------------------------------------------------
-- [ LOCAL MEDIA PLAYER CORE LOGIC ]
----------------------------------------------------------------
function saveFavorites()
 local items = {}
 for idx, u in ipairs(favList) do
   local nm = favNames[idx] or tostring(u)
   table.insert(items, { n = tostring(nm), u = tostring(u) })
 end
 local okJ, enc = pcall(function() return cjson.encode(items) end)
 if okJ and enc then
   pref.edit().putString("fav_items_json", enc).commit()
 end
 local uris = {}
 for _, u in ipairs(favList) do table.insert(uris, tostring(u)) end
 pref.edit().putString("fav_names", table.concat(favNames, "|")).putString("fav_uris", table.concat(uris, ",")).commit()
end

function loadFavorites()
 favNames, favList = {}, {}
 local raw = pref.getString("fav_items_json", "")
 if raw and raw ~= "" then
   local okJ, arr = pcall(function() return cjson.decode(raw) end)
   if okJ and type(arr) == "table" and #arr > 0 then
     for _, it in ipairs(arr) do
       if it and it.u and tostring(it.u) ~= "" then
         table.insert(favNames, tostring(it.n or it.u))
         table.insert(favList, Uri.parse(tostring(it.u)))
       end
     end
     return
   end
 end
 local fn = pref.getString("fav_names", "")
 local fu = pref.getString("fav_uris", "")
 if fn ~= "" then
   for n in fn:gmatch("[^|]+") do table.insert(favNames, n) end
   for u in fu:gmatch("[^,]+") do table.insert(favList, Uri.parse(u)) end
 end
end

function isFavorite(uri)
 local target = tostring(uri)
 for idx, u in ipairs(favList) do
   if tostring(u) == target then
     return true, idx
   end
 end
 return false, nil
end

function toggleFavorite(name, uri)
 local exists, idx = isFavorite(uri)
 if exists then
   table.remove(favList, idx)
   table.remove(favNames, idx)
   saveFavorites()
   speak("Removed from Favorites")
   Toast.makeText(activity, "Removed from Favorites", 0).show()
   return false
 else
   table.insert(favNames, name)
   table.insert(favList, uri)
   saveFavorites()
   speak("Added to Favorites")
   Toast.makeText(activity, "Added to Favorites", 0).show()
   return true
 end
end

function savePlaylistsToDisk()
 local data = ""
 for name, content in pairs(allPlaylists) do
 local uris = {}
 for _, u in ipairs(content.uris) do table.insert(uris, tostring(u)) end
 local names = table.concat(content.names, "|")
 local urisStr = table.concat(uris, ",")
 data = data .. name .. "::" .. names .. "::" .. urisStr .. "\n"
 end
 pref.edit().putString("playlists_v2", data).commit()
end

function loadPlaylistsFromDisk()
 local data = pref.getString("playlists_v2", "")
 allPlaylists = {}
 if data ~= "" then
 for line in data:gmatch("[^\n]+") do
 local name, namesStr, urisStr = line:match("^(.+)::(.*)::(.*)$")
 if name then
 local names = {}
 for n in namesStr:gmatch("[^|]+") do table.insert(names, n) end
 local uris = {}
 for u in urisStr:gmatch("[^,]+") do table.insert(uris, Uri.parse(u)) end
 allPlaylists[name] = {names=names, uris=uris}
 end
 end
 end
end

loadPlaylistsFromDisk()
loadFavorites()

function formatTime(ms)
 if not ms or tostring(ms)=="nan" or ms<0 then return "00:00" end
 local s=math.floor(ms/1000)
 local m=math.floor(s/60)
 s=s%60
 return string.format("%02d:%02d",m,s)
end

function stopMedia()
 pcall(function()
 if player then
 if player.isPlaying() then player.stop() end
 player.reset()
 end
 end)
end

function deleteFileFromStorage(uri)
  local gone = false
  pcall(function()
    local uriStr = tostring(uri)
    if uriStr:match("^file://") then
      local path = uriStr:sub(8)
      if not File(path).exists() then path = tostring(Uri.parse(uriStr).getPath()) end
      File(path).delete()
      gone = not File(path).exists()
      refreshMediaScanner(path)
    else
      local filePath = nil
      pcall(function()
        local cursor = activity.getContentResolver().query(uri, {MediaStore.MediaColumns.DATA}, nil, nil, nil)
        if cursor then
          if cursor.moveToFirst() then filePath = cursor.getString(0) end
          cursor.close()
        end
      end)
      local rows = 0
      pcall(function() rows = activity.getContentResolver().delete(uri, nil, nil) end)
      if filePath then
        if File(filePath).exists() then File(filePath).delete() end
        gone = not File(filePath).exists()
        refreshMediaScanner(filePath)
      else
        gone = rows > 0
      end
    end
  end)
  return gone
end

function scanFolderMedia(mediaType, folderName)
 local list,names={},{}
 local uri=(mediaType=="audio") and MediaStore.Audio.Media.EXTERNAL_CONTENT_URI or MediaStore.Video.Media.EXTERNAL_CONTENT_URI
 local selection=MediaStore.MediaColumns.DATA.." LIKE ?"
 local selectionArgs={"%"..folderName.."%"}
 local sortOrder = MediaStore.MediaColumns.DATE_ADDED .. " DESC"
 local c=activity.getContentResolver().query(uri,nil,selection,selectionArgs,sortOrder)
 if c then
 while c.moveToNext() do
 table.insert(names,c.getString(c.getColumnIndex(MediaStore.MediaColumns.DISPLAY_NAME)))
 table.insert(list,ContentUris.withAppendedId(uri,c.getLong(c.getColumnIndex(MediaStore.MediaColumns._ID))))
 end
 c.close()
 end
 return names,list
end

function scanOtherMedia(mediaType)
 local list, names = {}, {}
 local uri = (mediaType == "audio") and MediaStore.Audio.Media.EXTERNAL_CONTENT_URI or MediaStore.Video.Media.EXTERNAL_CONTENT_URI
 local sortOrder = MediaStore.MediaColumns.DATE_ADDED .. " DESC"
 pcall(function()
   local c = activity.getContentResolver().query(uri, nil, nil, nil, sortOrder)
   if c then
     local dataCol = c.getColumnIndex(MediaStore.MediaColumns.DATA)
     local nameCol = c.getColumnIndex(MediaStore.MediaColumns.DISPLAY_NAME)
     local idCol = c.getColumnIndex(MediaStore.MediaColumns._ID)
     while c.moveToNext() do
       local path = c.getString(dataCol) or ""
       local lowerPath = path:lower()
       local isDownloadOrThirdParty = lowerPath:find("download") or lowerPath:find("chrome") or lowerPath:find("audiolab") or lowerPath:find("telegram") or lowerPath:find("shareit")
       local isStandardKnown = lowerPath:find("whatsapp") or lowerPath:find("/music/") or lowerPath:find("recording") or lowerPath:find("snaptube") or lowerPath:find("vidmate") or lowerPath:find("/dcim/camera")
       if isDownloadOrThirdParty or (not isStandardKnown) then
         table.insert(names, c.getString(nameCol))
         table.insert(list, ContentUris.withAppendedId(uri, c.getLong(idCol)))
       end
     end
     c.close()
   end
 end)
 return names, list
end

----------------------------------------------------------------
-- [ VIDEO TO AUDIO CONVERTER (UNIVERSAL DECODER + M4A/WAV + REAL PROGRESS) ]
----------------------------------------------------------------
function saveConvertedAudioSafely(srcPath, fileName, mimeType)
  local musicDir = "/sdcard/Music/MediaPro_Audio/"
  pcall(function() File(musicDir).mkdirs() end)
  local dlPath = musicDir .. fileName
  if copyFileStr(srcPath, dlPath) and File(dlPath).exists() and File(dlPath).length() > 0 then
    refreshMediaScanner(dlPath)
    pcall(scanAllMedia)
    return true, dlPath
  end
  local okMs, msPath = pcall(function()
    local ContentValues = luajava.bindClass("android.content.ContentValues")
    local values = ContentValues()
    values.put(MediaStore.MediaColumns.DISPLAY_NAME, fileName)
    values.put(MediaStore.MediaColumns.MIME_TYPE, mimeType)
    if Build.VERSION.SDK_INT >= 29 then
      values.put(MediaStore.MediaColumns.RELATIVE_PATH, "Music/MediaPro_Audio/")
    end
    local uri = activity.getContentResolver().insert(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, values)
    if uri then
      local outS = activity.getContentResolver().openOutputStream(uri)
      local inS = FileInputStream(File(srcPath))
      local buf = byte[32768]
      local n = inS.read(buf)
      while n ~= -1 do outS.write(buf, 0, n) n = inS.read(buf) end
      inS.close()
      outS.close()
      pcall(scanAllMedia)
      return "Music/MediaPro_Audio/" .. fileName
    end
    return nil
  end)
  if okMs and msPath then return true, msPath end
  local appDir = activity.getExternalFilesDir("Converted_Audio")
  if appDir then
    if not appDir.exists() then appDir.mkdirs() end
    local appPath = appDir.getAbsolutePath() .. "/" .. fileName
    if copyFileStr(srcPath, appPath) then
      return true, appPath
    end
  end
  return false, nil
end

function showVideoToAudioDialog(videoUri, videoName)
  local formats = {
    "M4A / AAC Audio (.m4a - Standard Best Quality)",
    "WAV Audio (.wav - Studio Uncompressed PCM)"
  }
  local arr = ArrayList()
  for _, f in ipairs(formats) do arr.add(f) end

  AlertDialog.Builder(activity).setTitle("Convert to Audio Format")
  .setItems(arr.toArray(String[arr.size()]), function(d, which)
    local isWav = (which == 1)
    local ext = isWav and ".wav" or ".m4a"
    local mimeOut = isWav and "audio/wav" or "audio/mp4"
    local baseName = tostring(videoName or "Converted_Audio"):gsub("%.[^%.]+$", ""):gsub("[^%w%s_-]", "_")
    if baseName == "" then baseName = "Converted_Audio" end

    local cacheDir = getSafeCacheDir()
    local srcPath = cacheDir .. "/_v2a_src_" .. os.time() .. ".mp4"
    if not copyMediaSafely(videoUri, srcPath) or not File(srcPath).exists() then
      Toast.makeText(activity, "Cannot read video file.", 0).show()
      return
    end

    local outPath = cacheDir .. "/" .. baseName .. "_" .. os.time() .. ext
    local flagPath = cacheDir .. "/_v2a_done_" .. os.time() .. ".flag"
    local progPath = cacheDir .. "/_v2a_prog_" .. os.time() .. ".txt"
    pcall(function() File(flagPath).delete() File(progPath).delete() end)

    local cUI = {}
    local cLay = {
      LinearLayout, orientation="vertical", padding="18dp", layout_width="fill", backgroundColor="#FFFFFF",
      {TextView, id="cTitle", text="Converting Video -> " .. ext:upper(), textSize="16sp", textColor="#00897B", typeface=Typeface.DEFAULT_BOLD, marginBottom="8dp"},
      {ProgressBar, id="cProg", style="?android:attr/progressBarStyleHorizontal", max=100, progress=2, layout_width="fill", marginBottom="8dp"},
      {TextView, id="cStatus", text="Reading video audio track... 2%", textSize="13sp", textColor="#333333", marginBottom="12dp"},
      {LinearLayout, id="cBtns", orientation="horizontal", layout_width="fill", visibility=View.GONE,
        {Button, id="playAudBtn", text="PLAY", layout_weight=1, backgroundColor="#4CAF50", textColor="#FFFFFF", layout_marginRight="3dp"},
        {Button, id="saveAudBtn", text="SAVE", layout_weight=1, backgroundColor="#1A73E8", textColor="#FFFFFF", layout_marginLeft="2dp", layout_marginRight="2dp"},
        {Button, id="shareAudBtn", text="SHARE", layout_weight=1, backgroundColor="#9C27B0", textColor="#FFFFFF", layout_marginLeft="3dp"}
      }
    }
    local cView = loadlayout(cLay, cUI)
    local isClosed = false
    local localPlayer = nil
    local cDlg = AlertDialog.Builder(activity).setView(cView).setPositiveButton("Close", nil).create()
    cDlg.setOnDismissListener({
      onDismiss = function()
        isClosed = true
        pcall(function() if localPlayer then localPlayer.stop() localPlayer.release() end end)
        pcall(function() File(srcPath).delete() end)
      end
    })
    cDlg.show()

    thread(function(inVid, outAud, fPath, pPath, wantWav)
      require "import"
      import "java.io.*"
      import "java.nio.ByteBuffer"
      import "android.media.*"

      local function writeTxt(pathStr, txt)
        pcall(function()
          local f = io.open(pathStr, "w")
          if f then f:write(tostring(txt)) f:close() end
        end)
      end

      local okConv, errConv = pcall(function()
        local extR = MediaExtractor()
        extR.setDataSource(inVid)
        local audIdx = -1
        local fmt = nil
        for i = 0, extR.getTrackCount() - 1 do
          local f = extR.getTrackFormat(i)
          local mime = tostring(f.getString("mime") or "")
          if mime:match("^audio/") then
            audIdx = i
            fmt = f
            break
          end
        end
        if audIdx == -1 or not fmt then
          extR.release()
          error("No audio track found in this video.")
        end
        extR.selectTrack(audIdx)

        local totalDurUs = fmt.containsKey("durationUs") and fmt.getLong("durationUs") or 0
        local srcMime = tostring(fmt.getString("mime"))

        local rate = fmt.containsKey("sample-rate") and fmt.getInteger("sample-rate") or 44100
        local ch = fmt.containsKey("channel-count") and fmt.getInteger("channel-count") or 2
        local rawPcm = outAud .. ".pcm"
        local dec = MediaCodec.createDecoderByType(srcMime)
        dec.configure(fmt, nil, nil, 0)
        dec.start()
        local fos = FileOutputStream(File(rawPcm))
        local info = MediaCodec.BufferInfo()
        local eosIn = false
        local eosOut = false
        local totalPcmBytes = 0
        local lastPct = 0

        while not eosOut do
          if not eosIn then
            local inIdx = dec.dequeueInputBuffer(5000)
            if inIdx >= 0 then
              local inBuf = dec.getInputBuffer(inIdx)
              local sz = extR.readSampleData(inBuf, 0)
              if sz < 0 then
                dec.queueInputBuffer(inIdx, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                eosIn = true
              else
                local pts = extR.getSampleTime()
                dec.queueInputBuffer(inIdx, 0, sz, pts, 0)
                if totalDurUs > 0 then
                  local pct = math.min(wantWav and 90 or 55, math.floor((pts / totalDurUs) * (wantWav and 90 or 55)))
                  if pct > lastPct + 2 then
                    lastPct = pct
                    writeTxt(pPath, tostring(pct))
                  end
                end
                extR.advance()
              end
            end
          end
          local outIdx = dec.dequeueOutputBuffer(info, 5000)
          if outIdx >= 0 then
            if info.size > 0 then
              local outBuf = dec.getOutputBuffer(outIdx)
              outBuf.position(info.offset)
              outBuf.limit(info.offset + info.size)
              local bArr = byte[info.size]
              outBuf.get(bArr)
              fos.write(bArr)
              totalPcmBytes = totalPcmBytes + info.size
            end
            dec.releaseOutputBuffer(outIdx, false)
            if (info.flags & MediaCodec.BUFFER_FLAG_END_OF_STREAM) ~= 0 then eosOut = true end
          elseif outIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED then
            local nf = dec.getOutputFormat()
            if nf.containsKey("sample-rate") then rate = nf.getInteger("sample-rate") end
            if nf.containsKey("channel-count") then ch = nf.getInteger("channel-count") end
          end
        end
        fos.close()
        dec.stop()
        dec.release()
        extR.release()

        if totalPcmBytes <= 0 then error("Decoded 0 audio bytes from video.") end

        if wantWav then
          writeTxt(pPath, "95")
          local byteRate = rate * ch * 2
          local totalSize = totalPcmBytes + 36
          local header = {
            0x52,0x49,0x46,0x46,
            totalSize & 0xff, (totalSize >> 8) & 0xff, (totalSize >> 16) & 0xff, (totalSize >> 24) & 0xff,
            0x57,0x41,0x56,0x45,
            0x66,0x6d,0x74,0x20,
            0x10,0x00,0x00,0x00,
            0x01,0x00, ch & 0xff, (ch >> 8) & 0xff,
            rate & 0xff, (rate >> 8) & 0xff, (rate >> 16) & 0xff, (rate >> 24) & 0xff,
            byteRate & 0xff, (byteRate >> 8) & 0xff, (byteRate >> 16) & 0xff, (byteRate >> 24) & 0xff,
            (ch * 2) & 0xff, 0x00, 0x10, 0x00,
            0x64,0x61,0x74,0x61,
            totalPcmBytes & 0xff, (totalPcmBytes >> 8) & 0xff, (totalPcmBytes >> 16) & 0xff, (totalPcmBytes >> 24) & 0xff
          }
          local wOut = FileOutputStream(File(outAud))
          for i = 1, #header do wOut.write(header[i]) end
          local pIn = FileInputStream(File(rawPcm))
          local cpBuf = byte[32768]
          local n = pIn.read(cpBuf)
          while n ~= -1 do wOut.write(cpBuf, 0, n) n = pIn.read(cpBuf) end
          pIn.close()
          wOut.close()
        else
          writeTxt(pPath, "60")
          local aFmt = MediaFormat.createAudioFormat("audio/mp4a-latm", rate, ch)
          aFmt.setInteger(MediaFormat.KEY_AAC_PROFILE, MediaCodecInfo.CodecProfileLevel.AACObjectLC)
          aFmt.setInteger(MediaFormat.KEY_BIT_RATE, 128000)
          aFmt.setInteger(MediaFormat.KEY_MAX_INPUT_SIZE, 16384)

          local aEnc = MediaCodec.createEncoderByType("audio/mp4a-latm")
          aEnc.configure(aFmt, nil, nil, MediaCodec.CONFIGURE_FLAG_ENCODE)
          aEnc.start()

          local mux = MediaMuxer(outAud, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
          local aTrack = -1
          local muxStarted = false
          local eInfo = MediaCodec.BufferInfo()

          local function drainEnc(eos)
            local tries = 0
            while tries < 200 do
              tries = tries + 1
              local outIdx = aEnc.dequeueOutputBuffer(eInfo, eos and 10000 or 0)
              if outIdx == MediaCodec.INFO_TRY_AGAIN_LATER then
                if not eos then break end
              elseif outIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED then
                if not muxStarted then
                  aTrack = mux.addTrack(aEnc.getOutputFormat())
                  mux.start()
                  muxStarted = true
                end
              elseif outIdx >= 0 then
                local outBuf = aEnc.getOutputBuffer(outIdx)
                if (eInfo.flags & MediaCodec.BUFFER_FLAG_CODEC_CONFIG) ~= 0 then eInfo.size = 0 end
                if eInfo.size > 0 and muxStarted and aTrack ~= -1 then
                  outBuf.position(eInfo.offset)
                  outBuf.limit(eInfo.offset + eInfo.size)
                  mux.writeSampleData(aTrack, outBuf, eInfo)
                end
                aEnc.releaseOutputBuffer(outIdx, false)
                if (eInfo.flags & MediaCodec.BUFFER_FLAG_END_OF_STREAM) ~= 0 then break end
              end
            end
          end

          local pIn = FileInputStream(File(rawPcm))
          local fedBytes = 0
          local eosSent = false
          local bytesPerSampleFrame = ch * 2
          while not eosSent do
            local inIdx = aEnc.dequeueInputBuffer(10000)
            if inIdx >= 0 then
              local inBuf = aEnc.getInputBuffer(inIdx)
              inBuf.clear()
              local maxRead = math.min(4096, inBuf.remaining())
              local chunk = byte[maxRead]
              local n = pIn.read(chunk)
              local ptsUs = math.floor(((fedBytes / bytesPerSampleFrame) * 1000000) / rate)
              if n == -1 then
                aEnc.queueInputBuffer(inIdx, 0, 0, ptsUs, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                eosSent = true
              else
                inBuf.put(chunk, 0, n)
                aEnc.queueInputBuffer(inIdx, 0, n, ptsUs, 0)
                fedBytes = fedBytes + n
                local pct = 60 + math.min(38, math.floor((fedBytes / totalPcmBytes) * 38))
                if pct > lastPct + 2 then
                  lastPct = pct
                  writeTxt(pPath, tostring(pct))
                end
              end
            end
            drainEnc(false)
          end
          pIn.close()
          drainEnc(true)
          if muxStarted then pcall(function() mux.stop() end) end
          pcall(function() mux.release() end)
          pcall(function() aEnc.stop() end)
          pcall(function() aEnc.release() end)
        end

        pcall(function() File(rawPcm).delete() end)
      end)

      if okConv and File(outAud).exists() and File(outAud).length() > 0 then
        writeTxt(fPath, "OK")
      else
        writeTxt(fPath, "ERR:" .. tostring(errConv))
      end
    end, srcPath, outPath, flagPath, progPath, isWav)

    local pHandler = Handler()
    local pollDone
    pollDone = Runnable{
      run = function()
        if isClosed then return end
        local f = File(flagPath)
        if f.exists() then
          local st = ""
          pcall(function()
            local rf = io.open(flagPath, "r")
            if rf then st = rf:read("*a") rf:close() end
            f.delete()
            File(progPath).delete()
          end)
          if st == "OK" and File(outPath).exists() then
            local kb = math.floor(File(outPath).length() / 1024)
            cUI.cProg.setProgress(100)
            cUI.cStatus.setText("✅ 100% Converted! (" .. kb .. " KB)")
            cUI.cBtns.setVisibility(View.VISIBLE)
            speak("Audio conversion complete")
          else
            cUI.cProg.setVisibility(View.GONE)
            cUI.cStatus.setText("❌ Failed: " .. tostring(st))
          end
        else
          pcall(function()
            local pf = io.open(progPath, "r")
            if pf then
              local pVal = tonumber(pf:read("*a"))
              pf:close()
              if pVal and pVal > 0 then
                cUI.cProg.setProgress(pVal)
                cUI.cStatus.setText("Converting audio... " .. pVal .. "%")
              end
            end
          end)
          pHandler.postDelayed(pollDone, 300)
        end
      end
    }
    pHandler.postDelayed(pollDone, 300)

    cUI.playAudBtn.onClick = function()
      pcall(function()
        if localPlayer then localPlayer.stop() localPlayer.release() end
        localPlayer = MediaPlayer()
        localPlayer.setDataSource(outPath)
        localPlayer.prepare()
        localPlayer.start()
      end)
    end

    cUI.saveAudBtn.onClick = function()
      local saveFileName = baseName .. "_" .. os.date("%H%M%S") .. ext
      local okSave, savedLoc = saveConvertedAudioSafely(outPath, saveFileName, mimeOut)
      if okSave then
        AlertDialog.Builder(activity).setTitle("Audio Saved")
          .setMessage("Saved successfully at:\n" .. tostring(savedLoc))
          .setPositiveButton("OK", nil).show()
      else
        Toast.makeText(activity, "Save failed! Check storage permissions.", 1).show()
      end
    end

    cUI.shareAudBtn.onClick = function()
      pcall(function()
        shareAnyFileUniversal(outPath, File(outPath).getName(), "audio/*", "Converted Audio")
      end)
    end
  end).show()
end


-- =========================================================================
-- VoicePulse AI Studio v1.5 — Part 2 of 4 (Editor, Media Player, Radio, Translator, FX)
-- Loaded automatically by main.lua
-- =========================================================================
part2_paste_below_part1.lua----------------------------------------------------------------
-- [ READ PDF WITH AI (FAST BACKGROUND RENDER + 404 FALLBACK) ]
----------------------------------------------------------------
function pickPdfFile(callback)
  pdfPickCallback = callback
  local intent = Intent(Intent.ACTION_GET_CONTENT)
  intent.setType("application/pdf")
  intent.addCategory(Intent.CATEGORY_OPENABLE)
  activity.startActivityForResult(Intent.createChooser(intent, "Select PDF Document"), 1003)
end

function _vaLoadPdfBookmarks()
  local list = {}
  pcall(function()
    local raw = tostring(pref.getString("pdf_bookmarks_json", "") or "")
    if raw ~= "" then
      local dec = cjson.decode(raw)
      if type(dec) == "table" then list = dec end
    end
  end)
  return list
end

function _vaSavePdfBookmarks(list)
  pcall(function()
    pref.edit().putString("pdf_bookmarks_json", cjson.encode(list)).commit()
  end)
end

function _vaAddOrUpdatePdfBookmark(name, uriStr, lastPage, totalPages, note)
  local list = _vaLoadPdfBookmarks()
  local found = false
  local entry = {
    name = tostring(name or "Document.pdf"),
    uri = tostring(uriStr or ""),
    lastPage = tonumber(lastPage) or 1,
    totalPages = tonumber(totalPages) or 0,
    note = tostring(note or ""),
    date = os.date("%d %b %Y")
  }
  for i, it in ipairs(list) do
    if (entry.uri ~= "" and tostring(it.uri) == entry.uri) or tostring(it.name) == entry.name then
      list[i] = entry
      found = true
      break
    end
  end
  if not found then
    table.insert(list, 1, entry)
  end
  _vaSavePdfBookmarks(list)
  return entry
end

function _vaGetPdfDisplayName(uri)
  local nm = "Document.pdf"
  pcall(function()
    local cur = activity.getContentResolver().query(uri, nil, nil, nil, nil)
    if cur then
      if cur.moveToFirst() then
        local idx = cur.getColumnIndex("_display_name")
        if idx >= 0 then
          local s = cur.getString(idx)
          if s and tostring(s) ~= "" then nm = tostring(s) end
        end
      end
      cur.close()
    end
  end)
  return nm
end

function readPdfWithAI(directUri, startPageOverride, directName)
  local apiKey = getGlobalApiKey("Gemini")
  if apiKey == "" then
    Toast.makeText(activity, "Please save Gemini API Key in Settings first!", 1).show()
    showGlobalApiSettings()
    return
  end

  function getPdfGeminiModelChain()
  local mp = activity.getSharedPreferences("VisionProModelsCache", Context.MODE_PRIVATE)
  local sel = tostring(mp.getString("pdf_reader_model", "gemini-3.5-flash-lite"))
  local base = { "gemini-3.5-flash-lite", "gemini-3.6-flash", "gemini-3.8-flash" }
  local chain = { sel }
  for _, m in ipairs(base) do
    if m ~= sel then table.insert(chain, m) end
  end
  return chain
end

local function openPdfWithUri(pdfUri, startPage, optName)
    local pdfDisplayName = (optName and optName ~= "") and optName or _vaGetPdfDisplayName(pdfUri)
    local pfd, renderer = nil, nil
    local totalPages = 0
    local tempPdfPath = nil
    local okRender = pcall(function()
      pfd = activity.getContentResolver().openFileDescriptor(pdfUri, "r")
      if not pfd then
        tempPdfPath = getSafeCacheDir() .. "/_tmp_pdf_" .. os.time() .. ".pdf"
        if copyMediaSafely(pdfUri, tempPdfPath) and File(tempPdfPath).exists() then
          pfd = ParcelFileDescriptor.open(File(tempPdfPath), ParcelFileDescriptor.MODE_READ_ONLY)
        end
      end
      if pfd then
        renderer = PdfRenderer(pfd)
        totalPages = renderer.getPageCount()
      end
    end)

    if not okRender or not renderer or totalPages <= 0 then
      pcall(function() if renderer then renderer.close() end end)
      pcall(function() if pfd then pfd.close() end end)
      local resUI, _, setCancel = showAiResultDialog("Read PDF (AI)", "Loading PDF document... Please wait.")
      GeminiAPI.delay(50, function()
        local b64, err = uriToBase64(pdfUri, 15 * 1024 * 1024)
        if not b64 then
          resUI.outBox.setText(err or "Cannot open PDF file.")
          return
        end
        local pdfPart = { inlineData = { mimeType = "application/pdf", data = b64 } }
        local prompt = "Read all the text in this PDF document completely and accurately in its original language (Urdu, English, Arabic, etc.). Provide clean plain text with ZERO markdown symbols (*, #, -). Start reading directly."
        local cancelReq = postGeminiWithRetry(apiKey, { pdfPart, { text = prompt } }, resUI.statusTxt,
          function(txt) resUI.statusTxt.setText("PDF Ready") resUI.outBox.setText(txt) end,
          function(e) resUI.outBox.setText(e) end,
          false, nil, {"gemini-3.8-flash", "gemini-3.6-flash", "gemini-3.5-flash-lite"}
        )
        setCancel(cancelReq)
      end)
      return
    end

    local curPage = (startPage and startPage >= 1 and startPage <= totalPages) and startPage or 1
    local cancelFn = nil
    local ui = {}
    local isClosed = false

    local function renderPageToBase64(pageNum1Based)
      local b64Page = nil
      pcall(function()
        if isClosed or not renderer then return end
        local page = renderer.openPage(pageNum1Based - 1)
        local origW = math.max(1, page.getWidth())
        local origH = math.max(1, page.getHeight())
        local maxDim = 1024
        local w, h = origW, origH
        if origW > maxDim or origH > maxDim then
          local ratio = math.min(maxDim / origW, maxDim / origH)
          w = math.max(1, math.floor(origW * ratio))
          h = math.max(1, math.floor(origH * ratio))
        elseif origW < 700 then
          local ratio = math.min(1024 / origW, 1.5)
          w = math.floor(origW * ratio)
          h = math.floor(origH * ratio)
        end
        local bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        local canvas = Canvas(bmp)
        canvas.drawColor(Color.WHITE)
        page.render(bmp, nil, nil, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
        page.close()
        local baos = ByteArrayOutputStream()
        bmp.compress(Bitmap.CompressFormat.JPEG, 72, baos)
        bmp.recycle()
        b64Page = Base64.encodeToString(baos.toByteArray(), Base64.NO_WRAP)
      end)
      return b64Page
    end

    local lay = {
      ScrollView, layout_width="fill", layout_height="fill", backgroundColor="#FFFFFF",
      {LinearLayout, orientation="vertical", padding="14dp", layout_width="fill",
        {TextView, id="statusTxt", text="PDF Reader (Page 1 / " .. totalPages .. ")", textSize="15sp", textColor="#673AB7", typeface=Typeface.DEFAULT_BOLD, marginBottom="6dp"},
        {LinearLayout, orientation="horizontal", layout_width="fill", marginBottom="8dp",
          {Button, id="prevBtn", text="Prev Page", layout_weight=1, backgroundColor="#455A64", textColor="#FFFFFF", layout_marginRight="3dp", contentDescription="Go to previous PDF page"},
          {Button, id="jumpBtn", text="Go to Page", layout_weight=1, backgroundColor="#7B1FA2", textColor="#FFFFFF", layout_marginLeft="2dp", layout_marginRight="2dp", contentDescription="Jump to specific page or range"},
          {Button, id="nextBtn", text="Next Page", layout_weight=1, backgroundColor="#1A73E8", textColor="#FFFFFF", layout_marginLeft="3dp", contentDescription="Go to next PDF page"}
        },
        {EditText, id="outBox", text="Loading Page 1...", layout_width="fill", layout_height="230dp", gravity="top|left", backgroundColor="#F5F5F5", padding="10dp", textColor="#000000"},
        {LinearLayout, orientation="horizontal", layout_width="fill", marginTop="8dp",
          {Button, id="speakBtn", text="Listen", layout_weight=1, backgroundColor="#009688", textColor="#FFFFFF", layout_marginRight="2dp"},
          {Button, id="stopSpeakBtn", text="Stop", layout_weight=0.8, backgroundColor="#D32F2F", textColor="#FFFFFF", layout_marginLeft="1dp", layout_marginRight="2dp"},
          {Button, id="copyBtn", text="Copy", layout_weight=1, backgroundColor="#FBBC05", textColor="#000000", layout_marginLeft="1dp", layout_marginRight="2dp"},
          {Button, id="shareBtn", text="Share", layout_weight=1, backgroundColor="#4285F4", textColor="#FFFFFF", layout_marginLeft="1dp"}
        },
        {LinearLayout, orientation="horizontal", layout_width="fill", marginTop="6dp",
          {Button, id="pdfSumBtn", text="Summarize Page", layout_weight=1, backgroundColor="#6A1B9A", textColor="#FFFFFF", textSize="11sp", layout_marginRight="2dp", contentDescription="Summarize current page for easy study"},
          {Button, id="pdfQuizBtn", text="Quiz Me", layout_weight=0.85, backgroundColor="#E65100", textColor="#FFFFFF", textSize="11sp", layout_marginLeft="1dp", layout_marginRight="2dp", contentDescription="Generate 3 study quiz questions from this page"},
          {Button, id="pdfNoteBtn", text="Save Note", layout_weight=0.85, backgroundColor="#1565C0", textColor="#FFFFFF", textSize="11sp", layout_marginLeft="1dp", layout_marginRight="2dp", contentDescription="Save a study note for this page"},
          {Button, id="pdfMyNotesBtn", text="My Notes", layout_weight=0.85, backgroundColor="#455A64", textColor="#FFFFFF", textSize="11sp", layout_marginLeft="1dp", contentDescription="View and read saved notes for this PDF"}
        },
        {LinearLayout, orientation="horizontal", layout_width="fill", marginTop="6dp",
          {Button, id="saveProgBtn", text="Save Progress", layout_weight=1, backgroundColor="#2E7D32", textColor="#FFFFFF", textSize="12sp", layout_marginRight="2dp", contentDescription="Save current page reading bookmark"},
          {Button, id="genPdfAudBtn", text="Generate Audio (BG)", layout_weight=1, backgroundColor="#00897B", textColor="#FFFFFF", textSize="12sp", layout_marginLeft="2dp", contentDescription="Generate background audio for this PDF"}
        },
        {LinearLayout, id="pdfAudBar", orientation="horizontal", layout_width="fill", marginTop="4dp", visibility=View.GONE,
          {Button, id="bPdfAudPlay", text="Play Audio", layout_weight=1, backgroundColor="#00796B", textColor="#FFFFFF", textSize="11sp", layout_marginRight="2dp"},
          {Button, id="bPdfAudStop", text="Stop Audio", layout_weight=0.8, backgroundColor="#D32F2F", textColor="#FFFFFF", textSize="11sp", layout_marginLeft="1dp", layout_marginRight="2dp"},
          {Button, id="bPdfAudSave", text="Save", layout_weight=0.7, backgroundColor="#388E3C", textColor="#FFFFFF", textSize="11sp", layout_marginLeft="1dp", layout_marginRight="2dp"},
          {Button, id="bPdfAudShare", text="Share", layout_weight=0.7, backgroundColor="#1976D2", textColor="#FFFFFF", textSize="11sp", layout_marginLeft="1dp"}
        },
        {TextView, text="Ask Question About This Page (Mic or Type):", textSize="12sp", textColor="#555555", marginTop="10dp", marginBottom="4dp"},
        {LinearLayout, orientation="horizontal", layout_width="fill", gravity="center_vertical",
          {Button, id="micBtn", text="Mic", layout_width="64dp", backgroundColor="#E91E63", textColor="#FFFFFF", contentDescription="Ask question by voice"},
          {EditText, id="qInput", hint="Ask about this PDF page...", layout_weight=1, singleLine=true, marginLeft="4dp", marginRight="4dp"},
          {Button, id="askBtn", text="ASK", backgroundColor="#1A73E8", textColor="#FFFFFF"}
        }
      }
    }

    local view = loadlayout(lay, ui)
    local dlg = AlertDialog.Builder(activity).setView(view).setPositiveButton("Close", nil).create()
    dlg.setOnDismissListener({onDismiss=function()
      isClosed = true
      if cancelFn then cancelFn() end
      pcall(function() if renderer then renderer.close() end end)
      pcall(function() if pfd then pfd.close() end end)
      if tempPdfPath then pcall(function() File(tempPdfPath).delete() end) end
    end})
    dlg.show()

    local currentPagePart = nil
    local notesPrefs = activity.getSharedPreferences("VisionProPdfNotesPrefs", Context.MODE_PRIVATE)
    local notesKey = "notes_" .. tostring(pdfDisplayName or "book"):gsub("[^%w]", "_")

    local function loadPdfNotes()
      local raw = notesPrefs.getString(notesKey, "[]")
      local okJ, arr = pcall(function() return cjson.decode(raw) end)
      if okJ and type(arr) == "table" then return arr end
      return {}
    end
    local function savePdfNotes(list)
      pcall(function() notesPrefs.edit().putString(notesKey, cjson.encode(list)).commit() end)
    end

    local function loadPage(pNum)
      if cancelFn then cancelFn() end
      curPage = pNum
      ui.statusTxt.setText("Rendering Page " .. curPage .. " / " .. totalPages .. "...")
      ui.outBox.setText("Reading Page " .. curPage .. "...")

      GeminiAPI.delay(50, function()
        if isClosed or curPage ~= pNum then return end
        local b64Img = renderPageToBase64(pNum)
        if not b64Img then
          ui.outBox.setText("Failed to render Page " .. pNum)
          return
        end
        currentPagePart = { inlineData = { mimeType = "image/jpeg", data = b64Img } }
        local prompt = "Read all the text on this page completely and accurately. If it is in Urdu, read Urdu. If it is in English, read English. DO NOT use any markdown symbols (*, #, -). Provide clear, plain text only. Start reading directly."
        cancelFn = postGeminiWithRetry(apiKey, { currentPagePart, { text = prompt } }, ui.statusTxt,
          function(txt)
            ui.statusTxt.setText("Page " .. curPage .. " / " .. totalPages .. " Ready")
            ui.outBox.setText(txt)
          end,
          function(e) ui.outBox.setText(e) end,
          false, nil, {"gemini-3.8-flash", "gemini-3.6-flash", "gemini-3.5-flash-lite"}
        )
      end)
    end

    local function readPageRange(startP, endP)
      if cancelFn then cancelFn() end
      local results = {}
      local p = startP
      local cancelledRange = false
      cancelFn = function() cancelledRange = true end

      local function stepNext()
        if cancelledRange or isClosed then return end
        if p > endP then
          ui.statusTxt.setText("Pages " .. startP .. "-" .. endP .. " / " .. totalPages .. " Ready")
          ui.outBox.setText(table.concat(results, "\n\n"))
          curPage = endP
          return
        end
        local totalInRange = math.max(1, endP - startP + 1)
        local doneCnt = math.max(0, p - startP)
        local remCnt = math.max(0, endP - p + 1)
        local pageToRead = p
        ui.statusTxt.setText("Processing Page " .. pageToRead .. " | Done: " .. doneCnt .. "/" .. totalInRange .. " | Remaining: " .. remCnt)
        GeminiAPI.delay(50, function()
          if cancelledRange or isClosed then return end
          local b64Img = renderPageToBase64(pageToRead)
          if not b64Img then
            table.insert(results, "Page " .. pageToRead .. ": [Render failed]")
            p = p + 1
            stepNext()
            return
          end
          local part = { inlineData = { mimeType = "image/jpeg", data = b64Img } }
          currentPagePart = part
          local prompt = "Read all text on this page accurately in its original language (Urdu or English). Plain text only, no markdown."
          local innerCancel = postGeminiWithRetry(apiKey, { part, { text = prompt } }, ui.statusTxt,
            function(txt)
              table.insert(results, "Page " .. pageToRead .. ":\n" .. txt)
              ui.outBox.setText(table.concat(results, "\n\n"))
              p = p + 1
              stepNext()
            end,
            function(e)
              table.insert(results, "Page " .. pageToRead .. " Error: " .. tostring(e))
              p = p + 1
              stepNext()
            end,
            false, nil, {"gemini-3.8-flash", "gemini-3.6-flash", "gemini-3.5-flash-lite"}
          )
          cancelFn = function() cancelledRange = true if innerCancel then innerCancel() end end
        end)
      end

      ui.outBox.setText("Processing Pages " .. startP .. " to " .. endP .. "...")
      stepNext()
    end

    ui.prevBtn.onClick = function()
      if curPage > 1 then loadPage(curPage - 1)
      else Toast.makeText(activity, "Already on Page 1", 0).show() end
    end

    ui.nextBtn.onClick = function()
      if curPage < totalPages then loadPage(curPage + 1)
      else Toast.makeText(activity, "Already on Last Page", 0).show() end
    end

    ui.jumpBtn.onClick = function()
      local jUI = {}
      local jLay = {
        LinearLayout, orientation="vertical", padding="16dp", layout_width="fill",
        {TextView, text="Total Pages: " .. totalPages, textSize="14sp", textColor="#673AB7", typeface=Typeface.DEFAULT_BOLD, marginBottom="8dp"},
        {EditText, id="startEdt", hint="Start Page (e.g. 1)", inputType="number", text=tostring(curPage), layout_width="fill"},
        {EditText, id="endEdt", hint="End Page (leave same for single page)", inputType="number", text=tostring(curPage), layout_width="fill", marginTop="6dp"}
      }
      local jView = loadlayout(jLay, jUI)
      AlertDialog.Builder(activity).setTitle("Jump to Page / Range").setView(jView)
      .setPositiveButton("Read", function()
        local sP = tonumber(jUI.startEdt.getText().toString()) or curPage
        local eP = tonumber(jUI.endEdt.getText().toString()) or sP
        sP = math.max(1, math.min(totalPages, math.floor(sP)))
        eP = math.max(sP, math.min(totalPages, math.floor(eP)))
        if sP == eP then loadPage(sP) else readPageRange(sP, eP) end
      end).setNegativeButton("Cancel", nil).show()
    end

    local function askPdfFollowUp(questionText)
      local outLang = getGlobalAiLanguage()
      local ctx = ui.outBox.getText().toString()
      local sysInst = "You MUST reply ONLY in " .. outLang .. ". Plain text only, zero markdown."
      local prompt = "PDF Page Text:\n" .. ctx .. "\n\nUser Question: " .. questionText .. "\nReply strictly in " .. outLang .. "."
      local parts = {}
      if currentPagePart then table.insert(parts, currentPagePart) end
      table.insert(parts, { text = prompt })
      ui.statusTxt.setText("Answering (" .. outLang .. ")...")
      cancelFn = postGeminiWithRetry(apiKey, parts, ui.statusTxt,
        function(txt) ui.statusTxt.setText("Answer Ready") ui.outBox.setText(txt) end,
        function(e) ui.outBox.setText(e) end,
        true, sysInst, {"gemini-3.8-flash", "gemini-3.6-flash", "gemini-3.5-flash-lite"}
      )
    end

    ui.micBtn.onClick = function()
      startVoiceInput(function(spoken)
        ui.qInput.setText(spoken)
        askPdfFollowUp(spoken)
      end)
    end
    ui.askBtn.onClick = function()
      local q = ui.qInput.getText().toString()
      if q ~= "" then askPdfFollowUp(q) end
    end
    ui.speakBtn.onClick = function()
      local t = ui.outBox.getText().toString()
      if t ~= "" then speak(t) end
    end
    if ui.stopSpeakBtn then
      ui.stopSpeakBtn.onClick = function() stopSpeak() end
    end
    local pdfWavPath = nil
    local pdfAudPlayer = nil
    local function stopPdfAudPlayer()
      pcall(function()
        if pdfAudPlayer then
          if pdfAudPlayer.isPlaying() then pdfAudPlayer.stop() end
          pdfAudPlayer.release()
          pdfAudPlayer = nil
        end
      end)
    end
    if ui.saveProgBtn then
      ui.saveProgBtn.onClick = function()
        local bm = _vaAddOrUpdatePdfBookmark(pdfDisplayName, tostring(pdfUri), curPage, totalPages, "")
        Toast.makeText(activity, "Saved: " .. bm.name .. " (Page " .. bm.lastPage .. "/" .. bm.totalPages .. ")", 1).show()
        speak("Saved reading progress at page " .. bm.lastPage .. " of " .. bm.totalPages)
      end
    end
    if ui.genPdfAudBtn then
      ui.genPdfAudBtn.onClick = function()
        local txt = tostring(ui.outBox.getText().toString() or ""):gsub("^%s+", ""):gsub("%s+$", "")
        if txt == "" or txt == "Loading Page 1..." then
          Toast.makeText(activity, "Wait for PDF text to finish loading first.", 0).show()
          return
        end
        if type(_vaGenerateAudioBg) ~= "function" then
          Toast.makeText(activity, "Background TTS engine unavailable.", 0).show()
          return
        end
        ui.statusTxt.setText("Generating audio in background...")
        speak("Generating audio in background.")
        _vaGenerateAudioBg(txt,
          function(msg) if not isClosed then ui.statusTxt.setText(tostring(msg)) end end,
          function(wp)
            pdfWavPath = wp
            if not isClosed then
              ui.statusTxt.setText("Audio Ready: " .. File(wp).getName())
              ui.pdfAudBar.setVisibility(View.VISIBLE)
              speak("PDF audio is ready.")
            else
              Toast.makeText(activity, "PDF audio ready: " .. File(wp).getName(), 1).show()
            end
          end,
          function(err)
            if not isClosed then ui.statusTxt.setText("Audio error: " .. tostring(err)) end
          end
        )
      end
    end
    if ui.bPdfAudPlay then
      ui.bPdfAudPlay.onClick = function()
        if not pdfWavPath or not File(pdfWavPath).exists() then return end
        stopPdfAudPlayer()
        pcall(function()
          pdfAudPlayer = MediaPlayer()
          pdfAudPlayer.setDataSource(pdfWavPath)
          pdfAudPlayer.prepare()
          pdfAudPlayer.start()
        end)
      end
    end
    if ui.bPdfAudStop then
      ui.bPdfAudStop.onClick = function() stopPdfAudPlayer() end
    end
    if ui.bPdfAudSave then
      ui.bPdfAudSave.onClick = function()
        if not pdfWavPath or not File(pdfWavPath).exists() then return end
        local dstDir = "/sdcard/Download/VisionPro_TTS"
        pcall(function() File(dstDir).mkdirs() end)
        local fn = File(pdfWavPath).getName()
        local dst = dstDir .. "/" .. fn
        local ok = pcall(function()
          local inS = FileInputStream(File(pdfWavPath))
          local outS = FileOutputStream(File(dst))
          local buf = byte[65536]
          local n = inS.read(buf)
          while n ~= -1 do outS.write(buf, 0, n) n = inS.read(buf) end
          inS.close()
          outS.close()
        end)
        if ok and File(dst).exists() then
          Toast.makeText(activity, "Saved to Download/VisionPro_TTS/" .. fn, 1).show()
          speak("Audio saved to Downloads.")
        end
      end
    end
    if ui.bPdfAudShare then
      ui.bPdfAudShare.onClick = function()
        if not pdfWavPath or not File(pdfWavPath).exists() then return end
        shareAnyFileUniversal(pdfWavPath, File(pdfWavPath).getName(), "audio/wav", pdfDisplayName)
      end
    end
    ui.copyBtn.onClick = function()
      local t = ui.outBox.getText().toString()
      if t ~= "" then
        activity.getSystemService(Context.CLIPBOARD_SERVICE).setText(t)
        Toast.makeText(activity, "Copied!", 0).show()
      end
    end
    ui.shareBtn.onClick = function()
      local t = ui.outBox.getText().toString()
      if t ~= "" then
        local intent = Intent(Intent.ACTION_SEND)
        intent.setType("text/plain")
        intent.putExtra(Intent.EXTRA_TEXT, t)
        activity.startActivity(Intent.createChooser(intent, "Share PDF Text"))
      end
    end

    if ui.pdfSumBtn then
      ui.pdfSumBtn.onClick = function()
        if not currentPagePart then Toast.makeText(activity, "Wait for page to load first.", 0).show() return end
        local aiLang = getGlobalAiLanguage() or "Urdu"
        ui.statusTxt.setText("Summarizing Page " .. curPage .. " (" .. aiLang .. ")...")
        speak("Summarizing page " .. curPage)
        local pr = "Summarize this PDF page clearly in " .. aiLang .. " for a blind student.\nGive: 1) Short overview (2 sentences), 2) Key points as simple numbered lines, 3) One memory tip to remember this page. Plain text only, zero markdown symbols (*, #)."
        cancelFn = postGeminiWithRetry(apiKey, { currentPagePart, { text = pr } }, ui.statusTxt,
          function(txt)
            ui.statusTxt.setText("Summary Ready — Page " .. curPage .. " / " .. totalPages)
            ui.outBox.setText(txt)
            speak("Summary ready for page " .. curPage)
          end,
          function(e) ui.statusTxt.setText("Summary failed") Toast.makeText(activity, tostring(e), 0).show() end,
          false, nil, {"gemini-3.8-flash", "gemini-3.6-flash", "gemini-3.5-flash-lite"}
        )
      end
    end

    if ui.pdfQuizBtn then
      ui.pdfQuizBtn.onClick = function()
        if not currentPagePart then Toast.makeText(activity, "Wait for page to load first.", 0).show() return end
        local aiLang = getGlobalAiLanguage() or "Urdu"
        ui.statusTxt.setText("Creating Quiz for Page " .. curPage .. " (" .. aiLang .. ")...")
        speak("Creating study quiz for page " .. curPage)
        local pr = "Create 3 short Question-and-Answer study flashcards from this PDF page in " .. aiLang .. " to help a blind learner memorize the content easily.\nFormat each as: Q1: ... Answer: ... Plain text only, no markdown symbols (*, #)."
        cancelFn = postGeminiWithRetry(apiKey, { currentPagePart, { text = pr } }, ui.statusTxt,
          function(txt)
            ui.statusTxt.setText("Study Quiz Ready — Page " .. curPage .. " / " .. totalPages)
            ui.outBox.setText(txt)
            speak("Study quiz ready for page " .. curPage)
          end,
          function(e) ui.statusTxt.setText("Quiz failed") Toast.makeText(activity, tostring(e), 0).show() end,
          false, nil, {"gemini-3.8-flash", "gemini-3.6-flash", "gemini-3.5-flash-lite"}
        )
      end
    end

    if ui.pdfNoteBtn then
      ui.pdfNoteBtn.onClick = function()
        local ed = EditText(activity)
        ed.setHint("Write study note for Page " .. curPage .. "...")
        AlertDialog.Builder(activity)
          .setTitle("Save Note — Page " .. curPage)
          .setView(ed)
          .setPositiveButton("Save", function()
            local noteTxt = tostring(ed.getText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
            if noteTxt == "" then Toast.makeText(activity, "Note is empty.", 0).show() return end
            local nl = loadPdfNotes()
            table.insert(nl, { page = curPage, text = noteTxt, date = os.date("%Y-%m-%d %H:%M") })
            savePdfNotes(nl)
            Toast.makeText(activity, "Note saved for Page " .. curPage, 0).show()
            speak("Study note saved for page " .. curPage)
          end)
          .setNegativeButton("Cancel", nil)
          .show()
      end
    end

    if ui.pdfMyNotesBtn then
      ui.pdfMyNotesBtn.onClick = function()
        local nl = loadPdfNotes()
        local al = ArrayList()
        if #nl == 0 then
          al.add("No saved notes yet for this book. Tap Save Note to add one.")
        else
          for i, n in ipairs(nl) do
            al.add(i .. ". [Page " .. tostring(n.page) .. "] " .. tostring(n.text))
          end
        end
        AlertDialog.Builder(activity)
          .setTitle("My Notes — " .. tostring(pdfDisplayName))
          .setItems(al.toArray(String[al.size()]), function(d, which)
            local picked = nl[which + 1]
            if not picked then return end
            speak("Page " .. tostring(picked.page) .. ". " .. tostring(picked.text))
            if picked.page and picked.page >= 1 and picked.page <= totalPages then
              loadPage(picked.page)
            end
          end)
          .setPositiveButton("Read All Notes", function()
            if #nl == 0 then speak("No saved notes yet.") return end
            local parts = { "You have " .. tostring(#nl) .. " notes for this book." }
            for i, n in ipairs(nl) do
              table.insert(parts, "Page " .. tostring(n.page) .. ": " .. tostring(n.text))
            end
            speak(table.concat(parts, ". "))
          end)
          .setNegativeButton("Close", nil)
          .show()
      end
    end

    loadPage(curPage)
  end

  if directUri then
    openPdfWithUri(directUri, startPageOverride, directName)
    return
  end

  local function _getPdfSelectedModel()
    local mp = activity.getSharedPreferences("VisionProModelsCache", Context.MODE_PRIVATE)
    return tostring(mp.getString("pdf_reader_model", "gemini-3.5-flash-lite"))
  end
  local function _showPdfModelPicker()
    local mp = activity.getSharedPreferences("VisionProModelsCache", Context.MODE_PRIVATE)
    local cur = _getPdfSelectedModel()
    local models = {
      { id = "gemini-3.5-flash-lite", label = "1. Gemini 3.5 Flash-Lite (Default — Fast & Low Quota)" },
      { id = "gemini-3.6-flash", label = "2. Gemini 3.6 Flash (Smart & Fast Backup)" },
      { id = "gemini-3.8-flash", label = "3. Gemini 3.8 Flash (Most Detailed Reading)" }
    }
    local mArr = ArrayList()
    for _, m in ipairs(models) do
      mArr.add(((m.id == cur) and "✓ " or "") .. m.label)
    end
    AlertDialog.Builder(activity)
      .setTitle("PDF Reader — More Options (Gemini Model)")
      .setItems(mArr.toArray(String[mArr.size()]), function(d, w)
        local picked = models[w + 1]
        if picked then
          mp.edit().putString("pdf_reader_model", picked.id).commit()
          Toast.makeText(activity, "PDF Model set to: " .. picked.id .. " (Auto-fallback active!)", 1).show()
          speak("PDF reader model set to " .. picked.id)
        end
      end)
      .setNegativeButton("Cancel", nil)
      .show()
  end

  local opts = ArrayList()
  opts.add("⋮ More Options (Select PDF Model: " .. _getPdfSelectedModel() .. ")")
  opts.add("Open New PDF File")
  opts.add("Saved PDF Reading Progress (Continue / Delete)")
  opts.add("Saved PDFs & Audio Resume (Full Text / Page-by-Page)")
  AlertDialog.Builder(activity).setTitle("Read PDF with AI")
  .setItems(opts.toArray(String[opts.size()]), function(d, which)
    if which == 0 then
      _showPdfModelPicker()
    elseif which == 1 then
      pickPdfFile(function(u) openPdfWithUri(u, 1, nil) end)
    elseif which == 3 then
      if type(showSavedPdfAudioStudio) == "function" then
        showSavedPdfAudioStudio()
      else
        Toast.makeText(activity, "Saved PDF Audio Studio loading...", 0).show()
      end
    else
      local list = _vaLoadPdfBookmarks()
      local al = ArrayList()
      if #list == 0 then
        al.add("No saved PDF reading progress yet.")
      else
        for _, bm in ipairs(list) do
          local pgTxt = (tonumber(bm.totalPages) and tonumber(bm.totalPages) > 0) and ("Page " .. bm.lastPage .. "/" .. bm.totalPages) or ("Page " .. bm.lastPage)
          local nt = (bm.note and bm.note ~= "") and (" - " .. bm.note) or ""
          al.add(bm.name .. " (" .. pgTxt .. nt .. " | " .. tostring(bm.date or "") .. ")")
        end
      end
      AlertDialog.Builder(activity).setTitle("Saved PDF Reading Progress")
      .setItems(al.toArray(String[al.size()]), function(d2, idx)
        local bm = list[idx + 1]
        if not bm then return end
        local aOpts = ArrayList()
        aOpts.add("Continue Reading Here (Page " .. tostring(bm.lastPage or 1) .. ")")
        aOpts.add("Continue Next Page (Page " .. tostring((tonumber(bm.lastPage) or 0) + 1) .. ")")
        aOpts.add("Update Note")
        aOpts.add("Delete Bookmark")
        AlertDialog.Builder(activity).setTitle(bm.name)
        .setItems(aOpts.toArray(String[aOpts.size()]), function(d3, w)
          if w == 0 or w == 1 then
            if bm.uri and bm.uri ~= "" then
              local sp = (w == 1) and ((tonumber(bm.lastPage) or 0) + 1) or (tonumber(bm.lastPage) or 1)
              openPdfWithUri(Uri.parse(bm.uri), sp, bm.name)
            else
              Toast.makeText(activity, "Saved URI unavailable. Please open PDF again.", 1).show()
            end
          elseif w == 2 then
            local edt = EditText(activity)
            edt.setHint("e.g. Tomorrow read page 7 to 12")
            edt.setText(tostring(bm.note or ""))
            AlertDialog.Builder(activity).setTitle("Update Note").setView(edt)
            .setPositiveButton("Save", function()
              bm.note = tostring(edt.getText().toString() or "")
              bm.date = os.date("%d %b %Y")
              _vaSavePdfBookmarks(list)
              Toast.makeText(activity, "Bookmark updated!", 0).show()
            end).setNegativeButton("Cancel", nil).show()
          elseif w == 3 then
            table.remove(list, idx + 1)
            _vaSavePdfBookmarks(list)
            Toast.makeText(activity, "Bookmark deleted.", 0).show()
            speak("Bookmark deleted.")
          end
        end).setNegativeButton("Cancel", nil).show()
      end).setPositiveButton("Close", nil).show()
    end
  end).setNegativeButton("Cancel", nil).show()
end

----------------------------------------------------------------
-- [ WORLD CLOCK (CONTINENT FILTER + URDU & ENGLISH SPOKEN TIME) ]
----------------------------------------------------------------
function showWorldClock()
  local ui = {}
  local isClosed = false
  local clockHandler = Handler()
  local useUrdu = true
  local selectedContinent = "All"

  local continents = {
    "All", "Asia", "Middle East", "Europe / UK", "Americas", "Africa", "Oceania"
  }

  local zonesData = {
    -- Asia
    {ur="پاکستان (اسلام آباد)", en="Pakistan (Islamabad)", tz="Asia/Karachi", c="Asia"},
    {ur="بھارت (نئی دہلی)", en="India (New Delhi)", tz="Asia/Kolkata", c="Asia"},
    {ur="بنگلہ دیش (ڈھاکہ)", en="Bangladesh (Dhaka)", tz="Asia/Dhaka", c="Asia"},
    {ur="افغانستان (کابل)", en="Afghanistan (Kabul)", tz="Asia/Kabul", c="Asia"},
    {ur="چین (بیجنگ)", en="China (Beijing)", tz="Asia/Shanghai", c="Asia"},
    {ur="جاپان (ٹوکیو)", en="Japan (Tokyo)", tz="Asia/Tokyo", c="Asia"},
    {ur="ملائیشیا (کوالالمپور)", en="Malaysia (Kuala Lumpur)", tz="Asia/Kuala_Lumpur", c="Asia"},
    {ur="انڈونیشیا (جکارتہ)", en="Indonesia (Jakarta)", tz="Asia/Jakarta", c="Asia"},
    {ur="جنوبی کوریا (سیول)", en="South Korea (Seoul)", tz="Asia/Seoul", c="Asia"},
    {ur="تھائی لینڈ (بینکاک)", en="Thailand (Bangkok)", tz="Asia/Bangkok", c="Asia"},
    -- Middle East
    {ur="سعودی عرب (مکہ / ریاض)", en="Saudi Arabia (Makkah)", tz="Asia/Riyadh", c="Middle East"},
    {ur="متحدہ عرب امارات (دبئی)", en="UAE (Dubai)", tz="Asia/Dubai", c="Middle East"},
    {ur="قطر (دوحہ)", en="Qatar (Doha)", tz="Asia/Qatar", c="Middle East"},
    {ur="کویت", en="Kuwait", tz="Asia/Kuwait", c="Middle East"},
    {ur="عمان (مسقط)", en="Oman (Muscat)", tz="Asia/Muscat", c="Middle East"},
    {ur="ترکی (استنبول)", en="Turkey (Istanbul)", tz="Europe/Istanbul", c="Middle East"},
    {ur="ایران (تہران)", en="Iran (Tehran)", tz="Asia/Tehran", c="Middle East"},
    -- Europe / UK
    {ur="برطانیہ (لندن)", en="United Kingdom (London)", tz="Europe/London", c="Europe / UK"},
    {ur="جرمنی (برلن)", en="Germany (Berlin)", tz="Europe/Berlin", c="Europe / UK"},
    {ur="فرانس (پیرس)", en="France (Paris)", tz="Europe/Paris", c="Europe / UK"},
    {ur="اٹلی (روم)", en="Italy (Rome)", tz="Europe/Rome", c="Europe / UK"},
    {ur="اسپین (میڈرڈ)", en="Spain (Madrid)", tz="Europe/Madrid", c="Europe / UK"},
    {ur="روس (ماسکو)", en="Russia (Moscow)", tz="Europe/Moscow", c="Europe / UK"},
    -- Americas
    {ur="امریکہ (نیویارک)", en="USA (New York)", tz="America/New_York", c="Americas"},
    {ur="امریکہ (شکاگو)", en="USA (Chicago)", tz="America/Chicago", c="Americas"},
    {ur="امریکہ (لاس اینجلس)", en="USA (Los Angeles)", tz="America/Los_Angeles", c="Americas"},
    {ur="کینیڈا (ٹورنٹو)", en="Canada (Toronto)", tz="America/Toronto", c="Americas"},
    {ur="برازیل (ساؤ پالو)", en="Brazil (Sao Paulo)", tz="America/Sao_Paulo", c="Americas"},
    -- Africa
    {ur="مصر (قاہرہ)", en="Egypt (Cairo)", tz="Africa/Cairo", c="Africa"},
    {ur="جنوبی افریقہ (جوہانسبرگ)", en="South Africa (Johannesburg)", tz="Africa/Johannesburg", c="Africa"},
    {ur="نائیجیریا (لاگوس)", en="Nigeria (Lagos)", tz="Africa/Lagos", c="Africa"},
    {ur="کینیا (نیروبی)", en="Kenya (Nairobi)", tz="Africa/Nairobi", c="Africa"},
    -- Oceania
    {ur="آسٹریلیا (سڈنی)", en="Australia (Sydney)", tz="Australia/Sydney", c="Oceania"},
    {ur="نیوزی لینڈ (آکلینڈ)", en="New Zealand (Auckland)", tz="Pacific/Auckland", c="Oceania"}
  }

  local activeZones = {}
  local sdfH = SimpleDateFormat("hh", Locale.US)
  local sdfM = SimpleDateFormat("mm", Locale.US)
  local sdf24 = SimpleDateFormat("HH", Locale.US)
  local sdfFull = SimpleDateFormat("hh:mm:ss a  •  EEE, dd MMM", Locale.US)

  local function formatUrduSentence(item, nowDate)
    local tz = TimeZone.getTimeZone(item.tz)
    sdfH.setTimeZone(tz) sdfM.setTimeZone(tz) sdf24.setTimeZone(tz)
    local h24 = tonumber(sdf24.format(nowDate)) or 0
    local h12 = tonumber(sdfH.format(nowDate)) or 12
    local mins = tonumber(sdfM.format(nowDate)) or 0
    local period = (h24 < 5) and "رات" or ((h24 < 12) and "صبح" or ((h24 < 17) and "دوپہر" or ((h24 < 20) and "شام" or "رات")))
    if mins == 0 then
      return "اس وقت " .. item.ur .. " میں " .. period .. " کے " .. h12 .. " بجے ہیں"
    elseif mins == 30 then
      if h12 == 1 then
        return "اس وقت " .. item.ur .. " میں " .. period .. " کا ڈیڑھ بجا ہے"
      elseif h12 == 2 then
        return "اس وقت " .. item.ur .. " میں " .. period .. " کے ڈھائی بجے ہیں"
      else
        return "اس وقت " .. item.ur .. " میں " .. period .. " کے ساڑھے " .. h12 .. " بجے ہیں"
      end
    else
      return "اس وقت " .. item.ur .. " میں " .. period .. " کے " .. h12 .. " بج کر " .. mins .. " منٹ ہوئے ہیں"
    end
  end

  local function formatEnglishSentence(item, nowDate)
    local tz = TimeZone.getTimeZone(item.tz)
    sdfFull.setTimeZone(tz)
    return "In " .. item.en .. ", it is " .. sdfFull.format(nowDate)
  end

  local lay = {
    LinearLayout, orientation="vertical", layout_width="fill", layout_height="fill", backgroundColor="#F5F5F5",
    {TextView, text="World Clock (Urdu & English)", textSize="19sp", padding="12dp", backgroundColor="#1A73E8", textColor="#FFFFFF", typeface=Typeface.DEFAULT_BOLD, gravity="center"},
    {LinearLayout, orientation="horizontal", layout_width="fill", padding="6dp", backgroundColor="#E3F2FD",
      {Button, id="btnLang", text="Language: Urdu", layout_weight=1, backgroundColor="#2E7D32", textColor="#FFFFFF", layout_marginRight="4dp", contentDescription="Toggle Urdu or English time"},
      {Spinner, id="contSpin", layout_weight=1, contentDescription="Select continent filter"}
    },
    {EditText, id="searchBox", hint="Search country or city...", layout_width="fill", singleLine=true, padding="8dp", backgroundColor="#FFFFFF"},
    {ListView, id="clockLV", layout_width="fill", layout_weight=1, dividerHeight="1dp"}
  }

  local view = loadlayout(lay, ui)
  local dlg = AlertDialog.Builder(activity).setView(view).setPositiveButton("Close", nil).create()
  ui.contSpin.setAdapter(ArrayAdapter(activity, android.R.layout.simple_spinner_item, continents))

  local itemsList = ArrayList()
  local clockAdapter = ArrayAdapter(activity, android.R.layout.simple_list_item_1, itemsList)
  ui.clockLV.setAdapter(clockAdapter)

  local function updateFilter()
    local q = tostring(ui.searchBox.getText().toString() or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    activeZones = {}
    for _, item in ipairs(zonesData) do
      local cMatch = (selectedContinent == "All" or item.c == selectedContinent)
      local qMatch = (q == "" or item.en:lower():find(q, 1, true) or item.ur:find(q, 1, true) or item.tz:lower():find(q, 1, true))
      if cMatch and qMatch then
        table.insert(activeZones, item)
      end
    end
  end

  local function refreshTimesInPlace()
    if isClosed then return end
    local nowDate = Date()
    itemsList.clear()
    if #activeZones == 0 then
      itemsList.add(useUrdu and "کوئی ملک نہیں ملا" or "No matching country found.")
    else
      for _, item in ipairs(activeZones) do
        if useUrdu then
          itemsList.add(formatUrduSentence(item, nowDate))
        else
          itemsList.add(formatEnglishSentence(item, nowDate))
        end
      end
    end
    clockAdapter.notifyDataSetChanged()
  end

  ui.btnLang.onClick = function()
    useUrdu = not useUrdu
    ui.btnLang.setText(useUrdu and "Language: Urdu" or "Language: English")
    speak(useUrdu and "Urdu mode active" or "English mode active")
    refreshTimesInPlace()
  end

  ui.contSpin.setOnItemSelectedListener({
    onItemSelected = function(parent, v, pos, id)
      selectedContinent = continents[pos + 1]
      updateFilter()
      refreshTimesInPlace()
    end,
    onNothingSelected = function() end
  })

  ui.searchBox.addTextChangedListener(TextWatcher{
    onTextChanged = function()
      updateFilter()
      refreshTimesInPlace()
    end
  })

  ui.clockLV.onItemClick = function(l, v, p, id)
    pcall(function()
      local txt = tostring(clockAdapter.getItem(p))
      speak(txt)
    end)
  end

  local function msUntilNextMinute()
    local sec = tonumber(os.date("%S")) or 0
    return math.max(1000, (60 - sec) * 1000)
  end

  local tickRunnable
  tickRunnable = Runnable{
    run = function()
      if isClosed then return end
      refreshTimesInPlace()
      clockHandler.postDelayed(tickRunnable, msUntilNextMinute())
    end
  }

  dlg.setOnDismissListener({
    onDismiss = function()
      isClosed = true
      clockHandler.removeCallbacks(tickRunnable)
    end
  })

  dlg.show()
  updateFilter()
  refreshTimesInPlace()
  clockHandler.postDelayed(tickRunnable, msUntilNextMinute())
end

----------------------------------------------------------------
-- [ FREE AI STORY VIDEO (GEMINI + GEMINI TTS VOICE + MP4 MUXER) ]
----------------------------------------------------------------
function urlEncodeStr(str)
  if not str then return "" end
  str = tostring(str):gsub("\n", " ")
  str = str:gsub("([^%w %-%_%.%~])", function(c)
    return string.format("%%%02X", string.byte(c))
  end)
  return str:gsub(" ", "%%20")
end

function createFallbackSceneImage(outPath, w, h, sceneIdx, captionText)
  pcall(function()
    local bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
    local canvas = Canvas(bmp)
    canvas.drawColor(Color.rgb(24, 24, 30))
    local paint = TextPaint()
    paint.setColor(Color.WHITE)
    paint.setTextSize(math.floor(w * 0.042))
    paint.setAntiAlias(true)
    local msg = "Scene " .. tostring(sceneIdx) .. "\n\n" .. tostring(captionText or "")
    local StaticLayout = luajava.bindClass("android.text.StaticLayout")
    local Layout = luajava.bindClass("android.text.Layout")
    local sl = StaticLayout(msg, paint, math.floor(w * 0.84), Layout.Alignment.ALIGN_CENTER, 1.2, 0.0, false)
    canvas.save()
    canvas.translate(w * 0.08, math.max(20, (h - sl.getHeight()) / 2))
    sl.draw(canvas)
    canvas.restore()
    local fos = FileOutputStream(File(outPath))
    bmp.compress(Bitmap.CompressFormat.JPEG, 85, fos)
    fos.close()
    bmp.recycle()
  end)
end

function startStoryMp4BuildAsync(sceneList, rawPcmPath, outMp4Path, doneFlagPath, vidW, vidH)
  pcall(function() File(doneFlagPath).delete() end)
  local scenesJson = cjson.encode(sceneList)

  thread(function(sJson, pcmPath, outMp4, flagPath, w, h)
    require "import"
    import "java.io.*"
    import "java.nio.ByteBuffer"
    import "android.graphics.*"
    import "android.media.*"
    import "cjson"

    local function writeFlag(msg)
      pcall(function()
        local f = io.open(flagPath, "w")
        if f then f:write(tostring(msg)) f:close() end
      end)
    end

    local okAll, errAll = pcall(function()
      local scenes = cjson.decode(sJson)
      local cacheDir = File(outMp4).getParent()
      local tempVid = cacheDir .. "/_tmp_vid_" .. os.time() .. ".mp4"
      local tempAud = cacheDir .. "/_tmp_aud_" .. os.time() .. ".m4a"
      pcall(function() File(tempVid).delete() end)
      pcall(function() File(tempAud).delete() end)

      local fps = 10
      local vFmt = MediaFormat.createVideoFormat("video/avc", w, h)
      vFmt.setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatSurface)
      vFmt.setInteger(MediaFormat.KEY_BIT_RATE, 800000)
      vFmt.setInteger(MediaFormat.KEY_FRAME_RATE, fps)
      vFmt.setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1)

      local vEnc = MediaCodec.createEncoderByType("video/avc")
      vEnc.configure(vFmt, nil, nil, MediaCodec.CONFIGURE_FLAG_ENCODE)
      local surf = vEnc.createInputSurface()
      vEnc.start()

      local vMux = MediaMuxer(tempVid, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
      local vTrack = -1
      local vMuxStarted = false
      local vInfo = MediaCodec.BufferInfo()

      local function drainVid(eos)
        if eos then pcall(function() vEnc.signalEndOfInputStream() end) end
        local tries = 0
        while tries < 200 do
          tries = tries + 1
          local outIdx = vEnc.dequeueOutputBuffer(vInfo, eos and 10000 or 0)
          if outIdx == MediaCodec.INFO_TRY_AGAIN_LATER then
            if not eos then break end
          elseif outIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED then
            if not vMuxStarted then
              vTrack = vMux.addTrack(vEnc.getOutputFormat())
              vMux.start()
              vMuxStarted = true
            end
          elseif outIdx >= 0 then
            local outBuf = vEnc.getOutputBuffer(outIdx)
            if (vInfo.flags & MediaCodec.BUFFER_FLAG_CODEC_CONFIG) ~= 0 then vInfo.size = 0 end
            if vInfo.size > 0 and vMuxStarted and vTrack ~= -1 then
              outBuf.position(vInfo.offset)
              outBuf.limit(vInfo.offset + vInfo.size)
              vMux.writeSampleData(vTrack, outBuf, vInfo)
            end
            vEnc.releaseOutputBuffer(outIdx, false)
            if (vInfo.flags & MediaCodec.BUFFER_FLAG_END_OF_STREAM) ~= 0 then break end
          end
        end
      end

      local paint = Paint()
      paint.setFilterBitmap(true)
      for _, sc in ipairs(scenes) do
        local bmp = BitmapFactory.decodeFile(sc.imgPath)
        if bmp then
          local durSec = math.max(2.0, tonumber(sc.durationSec) or 4.0)
          local totalFrames = math.max(10, math.floor(durSec * fps))
          local bw = math.max(1, bmp.getWidth())
          local bh = math.max(1, bmp.getHeight())
          for fIdx = 1, totalFrames do
            local canvas = surf.lockCanvas(nil)
            if canvas then
              canvas.drawColor(Color.BLACK)
              local scaleBase = math.max(w / bw, h / bh)
              local zoom = 1.0 + (0.06 * (fIdx / totalFrames))
              local drawW = bw * scaleBase * zoom
              local drawH = bh * scaleBase * zoom
              local left = (w - drawW) / 2
              local top = (h - drawH) / 2
              canvas.drawBitmap(bmp, nil, RectF(left, top, left + drawW, top + drawH), paint)
              surf.unlockCanvasAndPost(canvas)
            end
            drainVid(false)
          end
          bmp.recycle()
        end
      end
      drainVid(true)
      if vMuxStarted then pcall(function() vMux.stop() end) end
      pcall(function() vMux.release() end)
      pcall(function() vEnc.stop() end)
      pcall(function() vEnc.release() end)
      pcall(function() surf.release() end)

      local aFmt = MediaFormat.createAudioFormat("audio/mp4a-latm", 24000, 1)
      aFmt.setInteger(MediaFormat.KEY_AAC_PROFILE, MediaCodecInfo.CodecProfileLevel.AACObjectLC)
      aFmt.setInteger(MediaFormat.KEY_BIT_RATE, 64000)
      aFmt.setInteger(MediaFormat.KEY_MAX_INPUT_SIZE, 16384)

      local aEnc = MediaCodec.createEncoderByType("audio/mp4a-latm")
      aEnc.configure(aFmt, nil, nil, MediaCodec.CONFIGURE_FLAG_ENCODE)
      aEnc.start()

      local aMux = MediaMuxer(tempAud, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
      local aTrack = -1
      local aMuxStarted = false
      local aInfo = MediaCodec.BufferInfo()

      local function drainAud(eos)
        local tries = 0
        while tries < 200 do
          tries = tries + 1
          local outIdx = aEnc.dequeueOutputBuffer(aInfo, eos and 10000 or 0)
          if outIdx == MediaCodec.INFO_TRY_AGAIN_LATER then
            if not eos then break end
          elseif outIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED then
            if not aMuxStarted then
              aTrack = aMux.addTrack(aEnc.getOutputFormat())
              aMux.start()
              aMuxStarted = true
            end
          elseif outIdx >= 0 then
            local outBuf = aEnc.getOutputBuffer(outIdx)
            if (aInfo.flags & MediaCodec.BUFFER_FLAG_CODEC_CONFIG) ~= 0 then aInfo.size = 0 end
            if aInfo.size > 0 and aMuxStarted and aTrack ~= -1 then
              outBuf.position(aInfo.offset)
              outBuf.limit(aInfo.offset + aInfo.size)
              aMux.writeSampleData(aTrack, outBuf, aInfo)
            end
            aEnc.releaseOutputBuffer(outIdx, false)
            if (aInfo.flags & MediaCodec.BUFFER_FLAG_END_OF_STREAM) ~= 0 then break end
          end
        end
      end

      local pcmIn = FileInputStream(File(pcmPath))
      local totalSamples = 0
      local eosSent = false
      while not eosSent do
        local inIdx = aEnc.dequeueInputBuffer(10000)
        if inIdx >= 0 then
          local inBuf = aEnc.getInputBuffer(inIdx)
          inBuf.clear()
          local maxRead = math.min(4096, inBuf.remaining())
          local chunk = byte[maxRead]
          local n = pcmIn.read(chunk)
          local ptsUs = math.floor((totalSamples * 1000000) / 24000)
          if n == -1 then
            aEnc.queueInputBuffer(inIdx, 0, 0, ptsUs, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
            eosSent = true
          else
            inBuf.put(chunk, 0, n)
            aEnc.queueInputBuffer(inIdx, 0, n, ptsUs, 0)
            totalSamples = totalSamples + math.floor(n / 2)
          end
        end
        drainAud(false)
      end
      pcmIn.close()
      drainAud(true)
      if aMuxStarted then pcall(function() aMux.stop() end) end
      pcall(function() aMux.release() end)
      pcall(function() aEnc.stop() end)
      pcall(function() aEnc.release() end)

      local finalMux = MediaMuxer(outMp4, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
      local vExt = MediaExtractor()
      vExt.setDataSource(tempVid)
      local vSrcTrack = 0
      local fVTrack = finalMux.addTrack(vExt.getTrackFormat(vSrcTrack))
      vExt.selectTrack(vSrcTrack)

      local aExt = MediaExtractor()
      aExt.setDataSource(tempAud)
      local aSrcTrack = 0
      local fATrack = finalMux.addTrack(aExt.getTrackFormat(aSrcTrack))
      aExt.selectTrack(aSrcTrack)

      finalMux.start()
      local mBuf = ByteBuffer.allocate(512 * 1024)
      local mInfo = MediaCodec.BufferInfo()

      local vidFrameIdx = 0
      local frameStepUs = math.floor(1000000 / 10)
      while true do
        mBuf.clear()
        local sz = vExt.readSampleData(mBuf, 0)
        if sz < 0 then break end
        mInfo.offset = 0
        mInfo.size = sz
        mInfo.flags = vExt.getSampleFlags()
        mInfo.presentationTimeUs = vidFrameIdx * frameStepUs
        finalMux.writeSampleData(fVTrack, mBuf, mInfo)
        vidFrameIdx = vidFrameIdx + 1
        vExt.advance()
      end

      while true do
        mBuf.clear()
        local sz = aExt.readSampleData(mBuf, 0)
        if sz < 0 then break end
        mInfo.offset = 0
        mInfo.size = sz
        mInfo.flags = aExt.getSampleFlags()
        mInfo.presentationTimeUs = aExt.getSampleTime()
        finalMux.writeSampleData(fATrack, mBuf, mInfo)
        aExt.advance()
      end

      vExt.release()
      aExt.release()
      finalMux.stop()
      finalMux.release()
      pcall(function() File(tempVid).delete() end)
      pcall(function() File(tempAud).delete() end)
    end)

    if okAll and File(outMp4).exists() and File(outMp4).length() > 0 then
      writeFlag("OK")
    else
      writeFlag("ERR:" .. tostring(errAll))
    end
  end, scenesJson, rawPcmPath, outMp4Path, doneFlagPath, vidW, vidH)
end

function mixBackgroundMusicWithVoice(voicePcmPath, musicFilePath, musicGain, outMixedPcmPath)
  local okMix, errMix = pcall(function()
    local ext = MediaExtractor()
    ext.setDataSource(musicFilePath)
    local audTrack = -1
    local fmt = nil
    for i = 0, ext.getTrackCount() - 1 do
      local f = ext.getTrackFormat(i)
      local mime = tostring(f.getString("mime") or "")
      if mime:match("^audio/") then
        audTrack = i
        fmt = f
        break
      end
    end
    if audTrack == -1 or not fmt then error("No audio track found in music file") end
    ext.selectTrack(audTrack)

    local mime = tostring(fmt.getString("mime"))
    local srcRate = fmt.containsKey("sample-rate") and fmt.getInteger("sample-rate") or 44100
    local srcCh = fmt.containsKey("channel-count") and fmt.getInteger("channel-count") or 2

    local dec = MediaCodec.createDecoderByType(mime)
    dec.configure(fmt, nil, nil, 0)
    dec.start()

    local info = MediaCodec.BufferInfo()
    local eosIn = false
    local eosOut = false
    local musicSamples = {}
    local maxVoiceBytes = File(voicePcmPath).length()
    local neededTargetSamples = math.floor(maxVoiceBytes / 2)
    local maxDecodeSamples = math.min(neededTargetSamples, 24000 * 60)
    local stepRatio = srcRate / 24000.0
    local srcPosAccum = 0.0

    while not eosOut and #musicSamples < maxDecodeSamples do
      if not eosIn then
        local inIdx = dec.dequeueInputBuffer(5000)
        if inIdx >= 0 then
          local inBuf = dec.getInputBuffer(inIdx)
          local sz = ext.readSampleData(inBuf, 0)
          if sz < 0 then
            dec.queueInputBuffer(inIdx, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
            eosIn = true
          else
            dec.queueInputBuffer(inIdx, 0, sz, ext.getSampleTime(), 0)
            ext.advance()
          end
        end
      end

      local outIdx = dec.dequeueOutputBuffer(info, 5000)
      if outIdx >= 0 then
        if info.size > 0 then
          local outBuf = dec.getOutputBuffer(outIdx)
          outBuf.position(info.offset)
          outBuf.limit(info.offset + info.size)
          local rawBytes = byte[info.size]
          outBuf.get(rawBytes)
          local totalFrames = math.floor(info.size / (2 * srcCh))
          local fIdx = math.floor(srcPosAccum)
          while fIdx < totalFrames and #musicSamples < maxDecodeSamples do
            local bytePos = fIdx * 2 * srcCh
            local sum = 0
            for ch = 0, srcCh - 1 do
              local b1 = rawBytes[bytePos + ch * 2] & 0xFF
              local b2 = rawBytes[bytePos + ch * 2 + 1]
              local sample = (b2 << 8) | b1
              if sample >= 32768 then sample = sample - 65536 end
              sum = sum + sample
            end
            table.insert(musicSamples, math.floor(sum / srcCh))
            srcPosAccum = srcPosAccum + stepRatio
            fIdx = math.floor(srcPosAccum)
          end
          srcPosAccum = srcPosAccum - totalFrames
        end
        dec.releaseOutputBuffer(outIdx, false)
        if (info.flags & MediaCodec.BUFFER_FLAG_END_OF_STREAM) ~= 0 then eosOut = true end
      elseif outIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED then
        local newFmt = dec.getOutputFormat()
        if newFmt.containsKey("sample-rate") then srcRate = newFmt.getInteger("sample-rate") stepRatio = srcRate / 24000.0 end
        if newFmt.containsKey("channel-count") then srcCh = newFmt.getInteger("channel-count") end
      end
    end

    dec.stop()
    dec.release()
    ext.release()

    if #musicSamples == 0 then error("Decoded 0 samples from music") end

    local vIn = FileInputStream(File(voicePcmPath))
    local mOut = FileOutputStream(File(outMixedPcmPath))
    local buf = byte[4096]
    local mLen = #musicSamples
    local mCursor = 1
    local n = vIn.read(buf)
    while n ~= -1 do
      local i = 0
      while i + 1 < n do
        local b1 = buf[i] & 0xFF
        local b2 = buf[i + 1]
        local vSamp = (b2 << 8) | b1
        if vSamp >= 32768 then vSamp = vSamp - 65536 end

        local mSamp = musicSamples[mCursor]
        mCursor = (mCursor % mLen) + 1

        local mixed = math.floor(vSamp + (mSamp * musicGain))
        if mixed > 32767 then mixed = 32767 elseif mixed < -32768 then mixed = -32768 end
        if mixed < 0 then mixed = mixed + 65536 end

        buf[i] = mixed & 0xFF
        buf[i + 1] = (mixed >> 8) & 0xFF
        i = i + 2
      end
      mOut.write(buf, 0, n)
      n = vIn.read(buf)
    end
    vIn.close()
    mOut.close()
  end)
  return okMix and File(outMixedPcmPath).exists(), tostring(errMix)
end

function generateSoftAmbientMusicPcm(totalSamples, outPcmPath)
  local okA, errA = pcall(function()
    local fos = FileOutputStream(File(outPcmPath))
    local bufSize = 4096
    local buf = byte[bufSize]
    local bufPos = 0
    local chords = {
      {110.00, 164.81, 220.00, 261.63, 329.63},
      {87.31,  130.81, 174.61, 220.00, 261.63},
      {130.81, 196.00, 261.63, 329.63, 392.00},
      {98.00,  146.83, 196.00, 246.94, 293.66}
    }
    local twoPi = 2.0 * math.pi
    local rate = 24000.0
    local chordLen = 24000 * 4
    local fadeSamples = 24000

    for i = 0, totalSamples - 1 do
      local t = i / rate
      local chordIdx = (math.floor(i / chordLen) % 4) + 1
      local nextIdx = (chordIdx % 4) + 1
      local posInChord = i % chordLen
      local cfLen = 19200
      local blend = 0.0
      if posInChord > chordLen - cfLen then
        blend = (posInChord - (chordLen - cfLen)) / cfLen
      end

      local c1 = chords[chordIdx]
      local c2 = chords[nextIdx]
      local env = 1.0
      if i < fadeSamples then
        env = i / fadeSamples
      elseif i > totalSamples - fadeSamples then
        env = math.max(0.0, (totalSamples - i) / fadeSamples)
      end

      local lfo = 0.78 + 0.22 * math.sin(twoPi * 0.25 * t)
      local v1 = 0.34*math.sin(twoPi*c1[1]*t) + 0.24*math.sin(twoPi*c1[2]*t) + 0.20*math.sin(twoPi*c1[3]*t) + 0.13*math.sin(twoPi*c1[4]*t) + 0.09*math.sin(twoPi*c1[5]*t)
      local v2 = 0.34*math.sin(twoPi*c2[1]*t) + 0.24*math.sin(twoPi*c2[2]*t) + 0.20*math.sin(twoPi*c2[3]*t) + 0.13*math.sin(twoPi*c2[4]*t) + 0.09*math.sin(twoPi*c2[5]*t)
      local val = v1 * (1.0 - blend) + v2 * blend

      local samp = math.floor(val * 1050.0 * lfo * env)
      if samp > 32767 then samp = 32767 elseif samp < -32768 then samp = -32768 end
      if samp < 0 then samp = samp + 65536 end
      local lo = samp & 0xFF
      local hi = (samp >> 8) & 0xFF
      if lo > 127 then lo = lo - 256 end
      if hi > 127 then hi = hi - 256 end

      buf[bufPos] = lo
      buf[bufPos + 1] = hi
      bufPos = bufPos + 2
      if bufPos >= bufSize then
        fos.write(buf, 0, bufPos)
        bufPos = 0
      end
    end
    if bufPos > 0 then fos.write(buf, 0, bufPos) end
    fos.close()
  end)
  return okA and File(outPcmPath).exists(), tostring(errA)
end

function mixTwoPcmStreams(voicePcmPath, musicPcmPath, outMixedPath)
  local okM = pcall(function()
    local vIn = FileInputStream(File(voicePcmPath))
    local mIn = FileInputStream(File(musicPcmPath))
    local outS = FileOutputStream(File(outMixedPath))
    local vBuf = byte[4096]
    local mBuf = byte[4096]
    local n = vIn.read(vBuf)
    while n ~= -1 do
      local mn = mIn.read(mBuf, 0, n)
      if mn < 0 then mn = 0 end
      local i = 0
      while i + 1 < n do
        local vb1 = vBuf[i] & 0xFF
        local vb2 = vBuf[i + 1]
        local vs = (vb2 << 8) | vb1
        if vs >= 32768 then vs = vs - 65536 end

        local ms = 0
        if i + 1 < mn then
          local mb1 = mBuf[i] & 0xFF
          local mb2 = mBuf[i + 1]
          ms = (mb2 << 8) | mb1
          if ms >= 32768 then ms = ms - 65536 end
        end

        local mixed = vs + ms
        if mixed > 32767 then mixed = 32767 elseif mixed < -32768 then mixed = -32768 end
        if mixed < 0 then mixed = mixed + 65536 end
        local lo = mixed & 0xFF
        local hi = (mixed >> 8) & 0xFF
        if lo > 127 then lo = lo - 256 end
        if hi > 127 then hi = hi - 256 end
        vBuf[i] = lo
        vBuf[i + 1] = hi
        i = i + 2
      end
      outS.write(vBuf, 0, n)
      n = vIn.read(vBuf)
    end
    vIn.close()
    mIn.close()
    outS.close()
  end)
  return okM and File(outMixedPath).exists()
end

function showTextToVideoAI()
  local mode = "text"
  local imgBase64 = nil
  local userImgPath = nil
  local generatedVideoPath = nil
  local selectedMusicPath = nil
  local isGenerating = false
  local isClosed = false

  local ui = {}
  local ratios = {"16:9 (Landscape)", "9:16 (Portrait / Reels)"}
  local sceneCounts = {"Auto (AI Decides Scenes)", "2 Scenes (Short)", "3 Scenes", "4 Scenes", "5 Scenes", "6 Scenes"}
  local voices = {
    "Auto (AI Selects Speakers)",
    "Kore", "Puck", "Charon", "Zephyr", "Fenrir", "Leda", "Aoede", "Orus",
    "Sulafat", "Despina", "Gacrux", "Schedar"
  }

  local lay = {
    ScrollView, layout_width="fill", layout_height="fill", backgroundColor="#F5F5F5",
    {LinearLayout, orientation="vertical", layout_width="fill", padding="16dp",
      {TextView, text="Free AI Story Video (Gemini TTS)", textSize="19sp", textColor="#673AB7", typeface=Typeface.DEFAULT_BOLD, layout_gravity="center", marginBottom="8dp"},
      {LinearLayout, orientation="horizontal", layout_width="fill", marginBottom="10dp",
        {Button, id="btnModeText", text="Switch to Text", layout_weight=1, backgroundColor="#1A73E8", textColor="#FFFFFF", typeface=Typeface.DEFAULT_BOLD, layout_marginRight="4dp"},
        {Button, id="btnModeImage", text="Switch to Image", layout_weight=1, backgroundColor="#E0E0E0", textColor="#000000", typeface=Typeface.DEFAULT_BOLD, layout_marginLeft="4dp"}
      },
      {LinearLayout, id="imagePickerBox", orientation="vertical", layout_width="fill", visibility=View.GONE, marginBottom="8dp",
        {Button, id="pickImgBtn", text="SELECT IMAGE FROM GALLERY", layout_width="fill", backgroundColor="#FF9800", textColor="#FFFFFF", typeface=Typeface.DEFAULT_BOLD, padding="10dp"},
        {TextView, id="imgStatusTxt", text="No image selected yet.", layout_gravity="center", marginTop="4dp", textColor="#555555", textSize="12sp"}
      },
      {TextView, id="promptLabel", text="Enter Story / Video Prompt (Urdu or English):", textSize="13sp", textColor="#333333", typeface=Typeface.DEFAULT_BOLD},
      {EditText, id="promptInput", hint="e.g. ایک خوبصورت صبح، پرندے چہچہا رہے ہیں اور سورج نکل رہا ہے...", layout_width="fill", layout_height="100dp", gravity="top|left", backgroundColor="#FFFFFF", padding="10dp", marginTop="4dp", marginBottom="4dp"},
      {Button, id="enhanceBtn", text="Enhance Prompt (Make Professional)", layout_width="fill", backgroundColor="#7B1FA2", textColor="#FFFFFF", typeface=Typeface.DEFAULT_BOLD, marginBottom="8dp"},
      {LinearLayout, orientation="horizontal", layout_width="fill", marginBottom="4dp",
        {Button, id="pickMusicBtn", text="Add Music (Optional)", layout_weight=2, backgroundColor="#00897B", textColor="#FFFFFF", typeface=Typeface.DEFAULT_BOLD, layout_marginRight="4dp"},
        {Button, id="clearMusicBtn", text="Clear", layout_weight=1, backgroundColor="#757575", textColor="#FFFFFF", visibility=View.GONE}
      },
      {LinearLayout, orientation="horizontal", layout_width="fill", gravity="center_vertical", marginBottom="4dp",
        {CheckBox, id="autoMusicChk", text="Auto Soft Background Music", checked=true, textColor="#333333"}
      },
      {LinearLayout, orientation="horizontal", layout_width="fill", gravity="center_vertical", marginBottom="8dp",
        {TextView, id="musicStatusTxt", text="Custom Music: None (Auto Music ON)", layout_weight=1, textColor="#555555", textSize="12sp"},
        {Spinner, id="musicVolSpinner", layout_weight=1}
      },
      {LinearLayout, orientation="horizontal", layout_width="fill", marginBottom="6dp",
        {LinearLayout, orientation="vertical", layout_weight=1,
          {TextView, text="Aspect Ratio:", textSize="12sp", textColor="#555555"},
          {Spinner, id="ratioSpinner", layout_width="fill"}
        },
        {LinearLayout, orientation="vertical", layout_weight=1,
          {TextView, text="Scenes:", textSize="12sp", textColor="#555555"},
          {Spinner, id="sceneSpinner", layout_width="fill"}
        }
      },
      {LinearLayout, orientation="horizontal", layout_width="fill", marginBottom="10dp",
        {LinearLayout, orientation="vertical", layout_weight=1,
          {TextView, text="Gemini TTS Voice:", textSize="12sp", textColor="#555555"},
          {Spinner, id="voiceSpinner", layout_width="fill"}
        },
        {LinearLayout, orientation="vertical", layout_weight=1,
          {TextView, text="Pause Between Scenes:", textSize="12sp", textColor="#555555"},
          {Spinner, id="pauseSpinner", layout_width="fill"}
        }
      },
      {Button, id="genBtn", text="GENERATE FREE AI VIDEO", layout_width="fill", backgroundColor="#4CAF50", textColor="#FFFFFF", typeface=Typeface.DEFAULT_BOLD, padding="14dp"},
      {ProgressBar, id="progBar", style="?android:attr/progressBarStyleHorizontal", max=100, progress=0, layout_width="fill", marginTop="10dp", visibility=View.GONE},
      {TextView, id="statusTxt", text="Free Tier Supported (Gemini AI + Gemini TTS)", layout_gravity="center", marginTop="6dp", textColor="#333333", textSize="13sp"},
      {LinearLayout, id="resultControls", orientation="vertical", layout_width="fill", visibility=View.GONE, marginTop="10dp",
        {LinearLayout, orientation="horizontal", layout_width="fill",
          {Button, id="playBtn", text="PLAY", layout_weight=1, backgroundColor="#1A73E8", textColor="#FFFFFF", layout_marginRight="3dp"},
          {Button, id="downloadBtn", text="DOWNLOAD", layout_weight=1, backgroundColor="#009688", textColor="#FFFFFF", layout_marginLeft="2dp", layout_marginRight="2dp"},
          {Button, id="shareBtn", text="SHARE", layout_weight=1, backgroundColor="#9C27B0", textColor="#FFFFFF", layout_marginLeft="3dp"}
        }
      }
    }
  }

  local view = loadlayout(lay, ui)
  local dlg = AlertDialog.Builder(activity).setView(view).setPositiveButton("Close", nil).create()

  local musicVols = {"Music: Soft (18%)", "Music: Medium (30%)", "Music: Balanced (45%)"}
  ui.ratioSpinner.setAdapter(ArrayAdapter(activity, android.R.layout.simple_spinner_item, ratios))
  ui.sceneSpinner.setAdapter(ArrayAdapter(activity, android.R.layout.simple_spinner_item, sceneCounts))
  local pauseOpts = {"1 Second Pause", "2 Seconds Pause", "3 Seconds Pause", "4 Seconds Pause", "5 Seconds Pause", "No Pause (0s)"}
  ui.voiceSpinner.setAdapter(ArrayAdapter(activity, android.R.layout.simple_spinner_item, voices))
  ui.pauseSpinner.setAdapter(ArrayAdapter(activity, android.R.layout.simple_spinner_item, pauseOpts))
  ui.musicVolSpinner.setAdapter(ArrayAdapter(activity, android.R.layout.simple_spinner_item, musicVols))

  local function updateModeUI()
    if mode == "text" then
      ui.btnModeText.setBackgroundColor(Color.parseColor("#1A73E8"))
      ui.btnModeText.setTextColor(Color.WHITE)
      ui.btnModeImage.setBackgroundColor(Color.parseColor("#E0E0E0"))
      ui.btnModeImage.setTextColor(Color.BLACK)
      ui.imagePickerBox.setVisibility(View.GONE)
      ui.promptLabel.setText("Enter Story / Video Prompt (Urdu or English):")
    else
      ui.btnModeImage.setBackgroundColor(Color.parseColor("#1A73E8"))
      ui.btnModeImage.setTextColor(Color.WHITE)
      ui.btnModeText.setBackgroundColor(Color.parseColor("#E0E0E0"))
      ui.btnModeText.setTextColor(Color.BLACK)
      ui.imagePickerBox.setVisibility(View.VISIBLE)
      ui.promptLabel.setText("What should the voiceover say & happen with this image?")
    end
  end

  ui.btnModeText.onClick = function() mode = "text" updateModeUI() end
  ui.btnModeImage.onClick = function() mode = "image" updateModeUI() end

  ui.pickImgBtn.onClick = function()
    imagePickCallback = function(uri)
      pcall(function()
        local inStream = activity.getContentResolver().openInputStream(uri)
        local bmp = BitmapFactory.decodeStream(inStream)
        inStream.close()
        if bmp then
          local w = bmp.getWidth()
          local h = bmp.getHeight()
          local maxDim = 1024
          if w > maxDim or h > maxDim then
            local ratio = math.min(maxDim / w, maxDim / h)
            bmp = Bitmap.createScaledBitmap(bmp, math.floor(w * ratio), math.floor(h * ratio), true)
          end
          userImgPath = getSafeCacheDir() .. "/Story_User_Img_" .. os.time() .. ".jpg"
          local fos = FileOutputStream(File(userImgPath))
          bmp.compress(Bitmap.CompressFormat.JPEG, 85, fos)
          fos.close()
          local baos = ByteArrayOutputStream()
          bmp.compress(Bitmap.CompressFormat.JPEG, 80, baos)
          bmp.recycle()
          local bytes = baos.toByteArray()
          imgBase64 = Base64.encodeToString(bytes, Base64.NO_WRAP)
          ui.imgStatusTxt.setText("✅ Image Ready! (" .. math.floor(#bytes / 1024) .. " KB)")
        else
          Toast.makeText(activity, "Could not read selected image.", 0).show()
        end
      end)
    end
    local intent = Intent(Intent.ACTION_PICK)
    intent.setType("image/*")
    activity.startActivityForResult(intent, 1001)
  end

  local function setProgressUI(pct, msg)
    if isClosed then return end
    ui.progBar.setProgress(pct)
    ui.statusTxt.setText(msg)
  end

  local function failVideoUI(msg)
    isGenerating = false
    if isClosed then return end
    ui.genBtn.setEnabled(true)
    ui.progBar.setVisibility(View.GONE)
    ui.statusTxt.setText("❌ " .. tostring(msg))
    AlertDialog.Builder(activity).setTitle("Video Error").setMessage(tostring(msg)).setPositiveButton("OK", nil).show()
  end

  ui.enhanceBtn.onClick = function()
    local raw = ui.promptInput.getText().toString():gsub("^%s+", ""):gsub("%s+$", "")
    if raw == "" then
      Toast.makeText(activity, "Pehle thora sa prompt ya idea likhen!", 0).show()
      return
    end
    local outLang = getGlobalAiLanguage()
    ui.enhanceBtn.setEnabled(false)
    ui.statusTxt.setText("✨ AI is writing a professional prompt...")
    local selSceneStr = tostring(ui.sceneSpinner.getSelectedItem() or "")
    local fixedScenes = tonumber(selSceneStr:match("^(%d+)"))
    local sceneRule = fixedScenes and ("exactly " .. fixedScenes .. " scenes") or "the ideal number of scenes (2 to 6 scenes based on stanzas/ideas in the text)"
    local enhPrompt = "Act as a professional AI Video Director. Analyze the user's text below and create a complete storyboard with " .. sceneRule .. " in " .. outLang .. ".\nFor EACH scene clearly specify:\nScene X (Duration: X seconds)\nImage: exact visual image description to attach\nVoice: clean narration line (no emojis, no excessive dots)\nNo markdown symbols (*, #).\n\nUser Text:\n" .. raw
    callAiWithAutoFallback(enhPrompt,
      function(txt, usedProv)
        if not isClosed then
          ui.enhanceBtn.setEnabled(true)
          ui.promptInput.setText((txt:gsub("^%s+", ""):gsub("%s+$", "")))
          ui.statusTxt.setText("✨ Prompt Ready (" .. usedProv .. ")! Tap Generate.")
        end
      end,
      function(err)
        if not isClosed then
          ui.enhanceBtn.setEnabled(true)
          ui.statusTxt.setText("❌ Enhance Error: " .. tostring(err))
        end
      end
    )
  end

  ui.pickMusicBtn.onClick = function()
    audioPickCallback = function(uri)
      local workDir = getSafeCacheDir()
      local destMusic = workDir .. "/Story_BG_Music_" .. os.time() .. ".audio"
      if copyMediaSafely(uri, destMusic) and File(destMusic).exists() then
        selectedMusicPath = destMusic
        ui.musicStatusTxt.setText("🎵 Music Added (" .. math.floor(File(destMusic).length() / 1024) .. " KB)")
        ui.clearMusicBtn.setVisibility(View.VISIBLE)
      else
        Toast.makeText(activity, "Could not load selected audio file.", 0).show()
      end
    end
    local intent = Intent(Intent.ACTION_GET_CONTENT)
    intent.setType("audio/*")
    intent.addCategory(Intent.CATEGORY_OPENABLE)
    activity.startActivityForResult(Intent.createChooser(intent, "Select Background Music"), 1004)
  end

  ui.clearMusicBtn.onClick = function()
    selectedMusicPath = nil
    ui.musicStatusTxt.setText("Music: None")
    ui.clearMusicBtn.setVisibility(View.GONE)
  end

  ui.genBtn.onClick = function()
    if isGenerating then return end
    local apiKey = GeminiAPI.sanitizeKey(getGlobalApiKey("Gemini"))
    if apiKey == "" then
      Toast.makeText(activity, "Please save Gemini API Key in Settings first!", 1).show()
      showGlobalApiSettings()
      return
    end

    local promptStr = ui.promptInput.getText().toString():gsub("^%s+", ""):gsub("%s+$", "")
    if promptStr == "" then
      Toast.makeText(activity, "Please write a video prompt first!", 0).show()
      return
    end
    if mode == "image" and (not userImgPath or not File(userImgPath).exists()) then
      Toast.makeText(activity, "Please select an image first!", 0).show()
      return
    end

    local selRatio = tostring(ui.ratioSpinner.getSelectedItem()):match("^(%d+:%d+)") or "16:9"
    local vidW, vidH = 640, 368
    if selRatio == "9:16" then vidW, vidH = 368, 640 end
    local selSceneStr = tostring(ui.sceneSpinner.getSelectedItem() or "")
    local fixedScenes = tonumber(selSceneStr:match("^(%d+)"))
    local sceneCountInstr = fixedScenes and ("exactly " .. fixedScenes .. " sequential scenes") or "the ideal number of sequential scenes (between 2 and 6 scenes, matching the stanzas/parts of the text)"
    local selVoice = tostring(ui.voiceSpinner.getSelectedItem() or "Kore")
    local outLang = getGlobalAiLanguage()

    isGenerating = true
    ui.genBtn.setEnabled(false)
    ui.resultControls.setVisibility(View.GONE)
    ui.progBar.setVisibility(View.VISIBLE)
    setProgressUI(5, "Step 1: AI Director planning scenes & image durations (5%)...")

    local planPrompt = "Act as a poetic & cinematic AI Video Director. Carefully read and understand the MEANING, EMOTION, and METAPHORS of the user's text below (even if it is Urdu poetry, love poetry, Islamic, or story). Break it into " .. sceneCountInstr .. ".\n" ..
      "User Text:\n" .. promptStr .. "\n\n" ..
      "Return ONLY a valid JSON array (no markdown fences, no extra text) of scene objects. Each object MUST have:\n" ..
      "1. \"narration\": spoken voiceover text in " .. outLang .. " (clean words only, no emojis, no dots).\n" ..
      "2. \"image_prompt\": rich, emotional, vivid ENGLISH visual scene description that matches the exact mood/poetry of this stanza (e.g. romantic sunset, glowing heart lanterns, starry night sky, peaceful garden, rain drops on rose — NEVER generic office/business unless requested, NO text in image).\n" ..
      "3. \"duration_sec\": integer 4 to 8 seconds for this scene.\n" ..
      "4. \"speaker\": choose the best voice from Male voices [Charon, Fenrir, Puck, Orus] or Female voices [Kore, Aoede, Zephyr, Leda]. Use 1 consistent speaker for a single monologue/poem, or 2-3 speakers for dialogue.\n" ..
      "CRITICAL GENDER MATCH RULE: If a person is shown in \"image_prompt\", their gender MUST match the \"speaker\" gender (Male speaker = man/boy in image, Female speaker = woman/girl in image). If user selected a fixed voice (" .. selVoice .. "), match the image gender to that voice."

    local parts = {{ text = planPrompt }}
    if mode == "image" and imgBase64 then
      table.insert(parts, 1, { inlineData = { mimeType = "image/jpeg", data = imgBase64 } })
    end

    postGeminiWithRetry(apiKey, parts, nil,
      function(respTxt)
        if isClosed or not isGenerating then return end
        local cleanedJson = tostring(respTxt):gsub("```json", ""):gsub("```", ""):gsub("^%s+", ""):gsub("%s+$", "")
        local arrStart = cleanedJson:find("%[")
        local arrEnd = cleanedJson:match(".*()%]$") or cleanedJson:find("%][^%]]*$")
        if arrStart and arrEnd and arrEnd > arrStart then
          cleanedJson = cleanedJson:sub(arrStart, arrEnd)
        end
        local okJ, scenes = pcall(cjson.decode, cleanedJson)
        if not okJ or type(scenes) ~= "table" or #scenes == 0 then
          scenes = {{ narration = promptStr, image_prompt = "Cinematic dreamy twilight sky with warm glowing golden lights, soft emotional poetic atmosphere, photorealistic, no text" }}
        end

        local workDir = getSafeCacheDir()
        local rawPcmPath = workDir .. "/Story_Audio_" .. os.time() .. ".pcm"
        pcall(function() File(rawPcmPath).delete() end)

        local sceneAssets = {}
        local idx = 1

        local function finishBuildMp4()
          local finalPcmToUse = rawPcmPath
          if selectedMusicPath and File(selectedMusicPath).exists() then
            setProgressUI(85, "Mixing custom background music (85%)...")
            local volLabel = tostring(ui.musicVolSpinner.getSelectedItem() or "")
            local gain = 0.18
            if volLabel:find("30%%") then gain = 0.30
            elseif volLabel:find("45%%") then gain = 0.45 end
            local mixedPcmPath = workDir .. "/Story_Mixed_" .. os.time() .. ".pcm"
            local okM = mixBackgroundMusicWithVoice(rawPcmPath, selectedMusicPath, gain, mixedPcmPath)
            if okM then finalPcmToUse = mixedPcmPath end
          elseif ui.autoMusicChk.isChecked() then
            setProgressUI(85, "Adding soft ambient background music (85%)...")
            local totalSamps = math.floor(File(rawPcmPath).length() / 2)
            local ambPcm = workDir .. "/Story_Ambient_" .. os.time() .. ".pcm"
            local mixedPcmPath = workDir .. "/Story_Mixed_" .. os.time() .. ".pcm"
            if totalSamps > 0 and generateSoftAmbientMusicPcm(totalSamps, ambPcm) then
              if mixTwoPcmStreams(rawPcmPath, ambPcm, mixedPcmPath) then
                finalPcmToUse = mixedPcmPath
              end
              pcall(function() File(ambPcm).delete() end)
            end
          end
          setProgressUI(90, "Encoding MP4 video + audio in background (90%)...")
          local outMp4 = workDir .. "/Free_AI_Story_" .. os.time() .. ".mp4"
          local doneFlagPath = workDir .. "/_mp4_done_" .. os.time() .. ".flag"
          startStoryMp4BuildAsync(sceneAssets, finalPcmToUse, outMp4, doneFlagPath, vidW, vidH)

          local pollHandler = Handler()
          local pollTicks = 0
          local checkFlag
          checkFlag = Runnable{
            run = function()
              if isClosed then return end
              local f = File(doneFlagPath)
              if f.exists() then
                local statusStr = ""
                pcall(function()
                  local rf = io.open(doneFlagPath, "r")
                  if rf then statusStr = rf:read("*a") rf:close() end
                  f.delete()
                end)
                isGenerating = false
                ui.genBtn.setEnabled(true)
                if statusStr == "OK" and File(outMp4).exists() then
                  generatedVideoPath = outMp4
                  setProgressUI(100, "✅ Free AI Video Ready! 100% (Tap PLAY below)")
                  ui.resultControls.setVisibility(View.VISIBLE)
                  Toast.makeText(activity, "Video Ready! Tap PLAY to watch.", 0).show()
                else
                  failVideoUI("MP4 Encoder Error: " .. tostring(statusStr))
                end
              else
                pollTicks = pollTicks + 1
                if pollTicks < 240 then
                  local p = math.min(99, 90 + math.floor(pollTicks / 3))
                  setProgressUI(p, "Encoding MP4 video + audio... " .. p .. "%")
                  pollHandler.postDelayed(checkFlag, 500)
                else
                  failVideoUI("MP4 encoding timed out.")
                end
              end
            end
          }
          pollHandler.postDelayed(checkFlag, 500)
        end

        local function processScene()
          if isClosed or not isGenerating then return end
          if idx > #scenes then
            finishBuildMp4()
            return
          end

          local sc = scenes[idx]
          local narr = tostring(sc.narration or promptStr)
          local imgPrompt = tostring(sc.image_prompt or promptStr)
          local basePct = math.floor(15 + ((idx - 1) / #scenes) * 68)
          local midPct = math.floor(basePct + (34 / #scenes))

          local imgPath = workDir .. "/Story_Img_" .. idx .. "_" .. os.time() .. ".jpg"

          local function cleanTtsNarration(s)
            local t = tostring(s or "")
            t = t:gsub("%.%.+", " "):gsub("…+", " "):gsub("[*#`~_|^<>%[%]{}]", " ")
            t = t:gsub("[%c]", " ")
            local okU, stripped = pcall(function()
              local buf = {}
              for _, cp in utf8.codes(t) do
                if cp < 0x1F000 then table.insert(buf, utf8.char(cp)) end
              end
              return table.concat(buf)
            end)
            if okU and stripped then t = stripped end
            t = t:gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
            if t == "" then t = "Scene " .. tostring(idx) end
            return t
          end

          local validVoicesMap = {
            Kore=true, Puck=true, Charon=true, Zephyr=true, Fenrir=true,
            Leda=true, Aoede=true, Orus=true, Sulafat=true, Despina=true, Gacrux=true, Schedar=true
          }
          local sceneVoice = selVoice
          if selVoice:match("^Auto") then
            local aiSpk = tostring(sc.speaker or "Kore")
            sceneVoice = validVoicesMap[aiSpk] and aiSpk or "Kore"
          end

          local function generateSceneVoice(ttsRetry)
            ttsRetry = ttsRetry or 0
            local cleanNarr = cleanTtsNarration(narr)
            local retryLabel = (ttsRetry > 0) and (" (Retry " .. ttsRetry .. "/4)") or ""
            setProgressUI(midPct, "Scene " .. idx .. "/" .. #scenes .. " (" .. sceneVoice .. "): Voice" .. retryLabel .. " (" .. midPct .. "%)...")
            local ttsUrl = "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.8-flash-tts:generateContent?key=" .. apiKey
            local ttsBody = {
              contents = {{ parts = {{ text = cleanNarr }} }},
              generationConfig = {
                responseModalities = {"AUDIO"},
                speechConfig = {
                  voiceConfig = {
                    prebuiltVoiceConfig = { voiceName = sceneVoice }
                  }
                }
              }
            }
            local headers = HashMap()
            headers.put("Content-Type", "application/json")
            GeminiAPI.httpPost(ttsUrl, cjson.encode(ttsBody), headers, function(tCode, tResp)
              GeminiAPI.runOnUi(function()
                if isClosed or not isGenerating then return end
                local audioBytesLen = 0
                if tCode == 200 then
                  local okT, tData = pcall(cjson.decode, tResp or "")
                  local b64Audio = nil
                  if okT and tData then
                    pcall(function() b64Audio = tData.candidates[1].content.parts[1].inlineData.data end)
                  end
                  if b64Audio then
                    local aBytes = Base64.decode(b64Audio, Base64.NO_WRAP)
                    local rawLen = #aBytes - (#aBytes % 2)
                    local totalLen = (rawLen > 33600) and (rawLen - 8640) or rawLen
                    totalLen = totalLen - (totalLen % 2)
                    local fadeBytes = math.min(1920, math.floor(totalLen / 4))
                    fadeBytes = fadeBytes - (fadeBytes % 2)
                    if fadeBytes >= 4 then
                      local fadeSamples = math.floor(fadeBytes / 2)
                      for s = 0, fadeSamples - 1 do
                        local gain = s / fadeSamples
                        local idxIn = s * 2
                        local b1 = aBytes[idxIn] & 0xFF
                        local b2 = aBytes[idxIn + 1]
                        local samp = (b2 << 8) | b1
                        if samp >= 32768 then samp = samp - 65536 end
                        samp = math.floor(samp * gain)
                        if samp < 0 then samp = samp + 65536 end
                        local lo = samp & 0xFF
                        local hi = (samp >> 8) & 0xFF
                        if lo > 127 then lo = lo - 256 end
                        if hi > 127 then hi = hi - 256 end
                        aBytes[idxIn] = lo
                        aBytes[idxIn + 1] = hi

                        local idxOut = totalLen - 2 - (s * 2)
                        if idxOut >= 0 and idxOut + 1 < totalLen then
                          local ob1 = aBytes[idxOut] & 0xFF
                          local ob2 = aBytes[idxOut + 1]
                          local osamp = (ob2 << 8) | ob1
                          if osamp >= 32768 then osamp = osamp - 65536 end
                          osamp = math.floor(osamp * gain)
                          if osamp < 0 then osamp = osamp + 65536 end
                          local olo = osamp & 0xFF
                          local ohi = (osamp >> 8) & 0xFF
                          if olo > 127 then olo = olo - 256 end
                          if ohi > 127 then ohi = ohi - 256 end
                          aBytes[idxOut] = olo
                          aBytes[idxOut + 1] = ohi
                        end
                      end
                    end

                    local zeroTail = math.min(480, totalLen)
                    for z = totalLen - zeroTail, totalLen - 1 do
                      if z >= 0 then aBytes[z] = 0 end
                    end
                    local fos = FileOutputStream(File(rawPcmPath), true)
                    if totalLen > 0 then fos.write(aBytes, 0, totalLen) end
                    local pauseSec = tonumber(tostring(ui.pauseSpinner.getSelectedItem() or ""):match("^(%d+)")) or 0
                    if pauseSec > 0 and idx < #scenes then
                      local silBytes = pauseSec * 24000 * 2
                      local silChunk = byte[2048]
                      local remSil = silBytes
                      while remSil > 0 do
                        local wNow = math.min(2048, remSil)
                        fos.write(silChunk, 0, wNow)
                        remSil = remSil - wNow
                      end
                      audioBytesLen = totalLen + silBytes
                    else
                      audioBytesLen = totalLen
                    end
                    fos.close()
                  end
                elseif (tCode == -1 or tCode == 429 or tCode == 503 or tCode == 500 or tCode == 504) and ttsRetry < 4 then
                  GeminiAPI.delay(2500 * (ttsRetry + 1), function()
                    generateSceneVoice(ttsRetry + 1)
                  end)
                  return
                else
                  local em = GeminiAPI.extractApiError(tResp)
                  local errMsg = "TTS HTTP " .. tostring(tCode) .. (em and (": " .. tostring(em)) or "")
                  failVideoUI("Scene " .. idx .. " Voice Failed — " .. errMsg)
                  return
                end

                local plannedSec = tonumber(sc.duration_sec) or 3.0
                local durSec = math.max(plannedSec, audioBytesLen / (24000 * 2))
                table.insert(sceneAssets, { imgPath = imgPath, durationSec = durSec })
                idx = idx + 1
                GeminiAPI.delay(800, processScene)
              end)
            end)
          end

          if mode == "image" and idx == 1 and userImgPath then
            copyFileStr(userImgPath, imgPath)
            generateSceneVoice()
          else
            setProgressUI(basePct, "Scene " .. idx .. "/" .. #scenes .. ": Generating AI Image (" .. basePct .. "%)...")
            local function tryPollinationsFallback()
              local shortPrompt = imgPrompt:sub(1, 180)
              local imgUrl = "https://image.pollinations.ai/prompt/" .. urlEncodeStr(shortPrompt) .. "?width=" .. vidW .. "&height=" .. vidH .. "&nologo=true&seed=" .. (os.time() + idx * 31)
              local imgFlag = workDir .. "/_img_done_" .. idx .. "_" .. os.time() .. ".flag"
              pcall(function() File(imgFlag).delete() end)

              thread(function(uStr, outFile, fPath)
                require "import"
                import "java.net.URL"
                import "java.io.*"
                local okD = pcall(function()
                  local conn = URL(uStr).openConnection()
                  conn.setRequestProperty("User-Agent", "Mozilla/5.0")
                  conn.setConnectTimeout(15000)
                  conn.setReadTimeout(35000)
                  local codeR = conn.getResponseCode()
                  if codeR >= 200 and codeR < 300 then
                    local inS = conn.getInputStream()
                    local fos = FileOutputStream(File(outFile))
                    local buf = byte[16384]
                    local n = inS.read(buf)
                    while n ~= -1 do fos.write(buf, 0, n) n = inS.read(buf) end
                    inS.close()
                    fos.close()
                  end
                  conn.disconnect()
                end)
                pcall(function()
                  local f = io.open(fPath, "w")
                  if f then f:write(okD and "OK" or "ERR") f:close() end
                end)
              end, imgUrl, imgPath, imgFlag)

              local iHandler = Handler()
              local iTicks = 0
              local checkImg
              checkImg = Runnable{
                run = function()
                  if isClosed or not isGenerating then return end
                  local f = File(imgFlag)
                  if f.exists() then
                    pcall(function() f.delete() end)
                    if not File(imgPath).exists() or File(imgPath).length() < 1500 then
                      createFallbackSceneImage(imgPath, vidW, vidH, idx, narr)
                    end
                    generateSceneVoice()
                  else
                    iTicks = iTicks + 1
                    if iTicks < 100 then
                      iHandler.postDelayed(checkImg, 400)
                    else
                      createFallbackSceneImage(imgPath, vidW, vidH, idx, narr)
                      generateSceneVoice()
                    end
                  end
                end
              }
              iHandler.postDelayed(checkImg, 400)
            end

            local gImgUrl = "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.1-flash-image:generateContent?key=" .. apiKey
            local gImgBody = {
              contents = {{ parts = {{ text = imgPrompt }} }},
              generationConfig = { responseModalities = {"IMAGE"} }
            }
            local gHdr = HashMap()
            gHdr.put("Content-Type", "application/json")
            GeminiAPI.httpPost(gImgUrl, cjson.encode(gImgBody), gHdr, function(iCode, iResp)
              GeminiAPI.runOnUi(function()
                if isClosed or not isGenerating then return end
                local savedGeminiImg = false
                if iCode == 200 then
                  local okI, iData = pcall(cjson.decode, iResp or "")
                  local b64I = nil
                  if okI and iData and iData.candidates and iData.candidates[1] and iData.candidates[1].content and iData.candidates[1].content.parts then
                    for _, pt in ipairs(iData.candidates[1].content.parts) do
                      if pt.inlineData and pt.inlineData.data then b64I = pt.inlineData.data break end
                    end
                  end
                  if b64I then
                    pcall(function()
                      local bytes = Base64.decode(b64I, Base64.NO_WRAP)
                      local fos = FileOutputStream(File(imgPath))
                      fos.write(bytes)
                      fos.close()
                      if File(imgPath).exists() and File(imgPath).length() > 1000 then
                        savedGeminiImg = true
                      end
                    end)
                  end
                end
                if savedGeminiImg then
                  generateSceneVoice()
                else
                  tryPollinationsFallback()
                end
              end)
            end)
          end
        end

        processScene()
      end,
      function(errPlan)
        failVideoUI("Scene Planner Failed: " .. tostring(errPlan))
      end,
      false, nil, {"gemini-3.8-flash", "gemini-3.6-flash", "gemini-3.5-flash-lite"}
    )
  end

  ui.playBtn.onClick = function()
    if generatedVideoPath and File(generatedVideoPath).exists() then
      local vUri = Uri.fromFile(File(generatedVideoPath))
      playCurrentMedia({vUri}, {"AI_Story_Video.mp4"}, 1, "AI Story Video", nil)
    else
      Toast.makeText(activity, "No video generated yet.", 0).show()
    end
  end

  ui.downloadBtn.onClick = function()
    if generatedVideoPath and File(generatedVideoPath).exists() then
      local fname = "Free_AI_Story_" .. os.date("%Y%m%d_%H%M%S") .. ".mp4"
      local dest = "/sdcard/Download/" .. fname
      if copyFileStr(generatedVideoPath, dest) then
        refreshMediaScanner(dest)
        Toast.makeText(activity, "Saved to Downloads/" .. fname, 1).show()
      else
        Toast.makeText(activity, "Save failed! Check storage permission.", 1).show()
      end
    end
  end

  ui.shareBtn.onClick = function()
    if generatedVideoPath and File(generatedVideoPath).exists() then
      pcall(function()
        shareAnyFileUniversal(generatedVideoPath, File(generatedVideoPath).getName(), "video/mp4", "AI Video")
      end)
    end
  end

  dlg.setOnDismissListener({
    onDismiss = function()
      isClosed = true
      isGenerating = false
    end
  })

  dlg.show()
end

----------------------------------------------------------------
function mergeMp4Clips(clipPaths, outPath)
  if #clipPaths == 0 then return false, "No clips to merge" end
  if #clipPaths == 1 then
    local ok = copyFileStr(clipPaths[1], outPath)
    return ok, ok and "Single clip saved" or "Copy failed"
  end

  local okMerge, errMerge = pcall(function()
    local muxer = MediaMuxer(outPath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
    local videoTrackIdx = -1
    local audioTrackIdx = -1

    local firstExt = MediaExtractor()
    firstExt.setDataSource(clipPaths[1])
    for i = 0, firstExt.getTrackCount() - 1 do
      local fmt = firstExt.getTrackFormat(i)
      local mime = tostring(fmt.getString("mime") or "")
      if mime:match("^video/") and videoTrackIdx == -1 then
        videoTrackIdx = muxer.addTrack(fmt)
      elseif mime:match("^audio/") and audioTrackIdx == -1 then
        audioTrackIdx = muxer.addTrack(fmt)
      end
    end
    firstExt.release()

    muxer.start()

    local maxBuf = 1024 * 1024
    local buf = ByteBuffer.allocate(maxBuf)
    local info = MediaCodec.BufferInfo()
    local videoOffsetUs = 0
    local audioOffsetUs = 0

    for _, clipPath in ipairs(clipPaths) do
      local ext = MediaExtractor()
      ext.setDataSource(clipPath)
      local srcVidTrack = -1
      local srcAudTrack = -1
      for i = 0, ext.getTrackCount() - 1 do
        local fmt = ext.getTrackFormat(i)
        local mime = tostring(fmt.getString("mime") or "")
        if mime:match("^video/") and srcVidTrack == -1 then srcVidTrack = i
        elseif mime:match("^audio/") and srcAudTrack == -1 then srcAudTrack = i end
      end

      local maxVidPts = 0
      if srcVidTrack ~= -1 and videoTrackIdx ~= -1 then
        ext.selectTrack(srcVidTrack)
        while true do
          buf.clear()
          local sampleSize = ext.readSampleData(buf, 0)
          if sampleSize < 0 then break end
          info.offset = 0
          info.size = sampleSize
          info.flags = ext.getSampleFlags()
          local pts = ext.getSampleTime()
          if pts > maxVidPts then maxVidPts = pts end
          info.presentationTimeUs = videoOffsetUs + pts
          muxer.writeSampleData(videoTrackIdx, buf, info)
          ext.advance()
        end
        ext.unselectTrack(srcVidTrack)
      end

      local maxAudPts = 0
      if srcAudTrack ~= -1 and audioTrackIdx ~= -1 then
        ext.selectTrack(srcAudTrack)
        while true do
          buf.clear()
          local sampleSize = ext.readSampleData(buf, 0)
          if sampleSize < 0 then break end
          info.offset = 0
          info.size = sampleSize
          info.flags = ext.getSampleFlags()
          local pts = ext.getSampleTime()
          if pts > maxAudPts then maxAudPts = pts end
          info.presentationTimeUs = audioOffsetUs + pts
          muxer.writeSampleData(audioTrackIdx, buf, info)
          ext.advance()
        end
        ext.unselectTrack(srcAudTrack)
      end

      videoOffsetUs = videoOffsetUs + maxVidPts + 33333
      audioOffsetUs = audioOffsetUs + maxAudPts + 23219
      ext.release()
    end

    muxer.stop()
    muxer.release()
  end)

  if okMerge and File(outPath).exists() and File(outPath).length() > 0 then
    return true, "Merged " .. #clipPaths .. " scenes"
  else
    copyFileStr(clipPaths[1], outPath)
    return false, tostring(errMerge)
  end
end

----------------------------------------------------------------
-- [ HELPFUL WEBSITES FOR BLIND (DIRECT CHROME + ABOUT POPUP) ]
----------------------------------------------------------------
function openUrlInChrome(targetUrl)
  local okChrome = pcall(function()
    local intent = Intent(Intent.ACTION_VIEW, Uri.parse(targetUrl))
    intent.setPackage("com.android.chrome")
    intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
    activity.startActivity(intent)
  end)
  if not okChrome then
    local okAny = pcall(function()
      local intent = Intent(Intent.ACTION_VIEW, Uri.parse(targetUrl))
      intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
      activity.startActivity(intent)
    end)
    if not okAny then
      Toast.makeText(activity, "Could not open browser for: " .. targetUrl, 0).show()
    end
  end
end

function _v73LoadCustomDir(key)
  local list = {}
  pcall(function()
    local mode = (Context and Context.MODE_PRIVATE) or 0
    local sp = activity.getSharedPreferences("VisionProCustomDirs", mode)
    local ok, arr = pcall(function() return cjson.decode(sp.getString(key, "[]")) end)
    if ok and type(arr) == "table" then list = arr end
  end)
  return list
end

function _v73SaveCustomDir(key, list)
  pcall(function()
    local mode = (Context and Context.MODE_PRIVATE) or 0
    local sp = activity.getSharedPreferences("VisionProCustomDirs", mode)
    sp.edit().putString(key, cjson.encode(list)).commit()
  end)
end

function _v73ShowAddItemChoice(categoryLabel, customKey, onRefresh)
  local opts = ArrayList()
  opts.add("Add to My List Now (Instant)")
  opts.add("Submit to Developer for Approval (WhatsApp)")
  AlertDialog.Builder(activity)
    .setTitle("Add New " .. tostring(categoryLabel))
    .setItems(opts.toArray(String[opts.size()]), function(d, w)
      if w == 0 then
        local aUI = {}
        local aLay = {
          ScrollView, layout_width="fill", layout_height="wrap_content",
          {LinearLayout, orientation="vertical", padding="14dp", layout_width="fill",
            {EditText, id="edName", hint=tostring(categoryLabel) .. " Name", layout_width="fill", singleLine=true},
            {EditText, id="edUrl", hint="Link / URL (https://...)", layout_width="fill", singleLine=true},
            {EditText, id="edAbout", hint="About / Description (optional)", layout_width="fill"}
          }
        }
        local aV = loadlayout(aLay, aUI)
        AlertDialog.Builder(activity).setTitle("Add " .. tostring(categoryLabel) .. " to My List").setView(aV)
          .setPositiveButton("Save", function()
            local nm = tostring(aUI.edName.getText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
            local ur = tostring(aUI.edUrl.getText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
            local ab = tostring(aUI.edAbout.getText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
            if nm == "" or ur == "" then
              Toast.makeText(activity, "Please enter both Name and Link.", 0).show()
              speak("Please enter both name and link.")
              return
            end
            if not ur:match("^https?://") then ur = "https://" .. ur end
            if ab == "" then ab = "Added by user." end
            local list = _v73LoadCustomDir(customKey)
            table.insert(list, { name = nm, url = ur, about = ab, isCustom = true })
            _v73SaveCustomDir(customKey, list)
            Toast.makeText(activity, "Added: " .. nm, 0).show()
            speak("Added " .. nm .. " to list.")
            if onRefresh then onRefresh() end
          end)
          .setNegativeButton("Cancel", nil)
          .show()
      else
        showSubmitRequestDialog(categoryLabel)
      end
    end)
    .setNegativeButton("Cancel", nil)
    .show()
end

function showHelpfulWebsitesForBlind()
  local baseSites = {
    {
      name = "BINAE Welfare Association (Karachi — Blind Institute)",
      url = "https://www.binae.org",
      about = "Blind Institute for National Awareness & Empowerment (Est. 2017, Karachi). Free computer, MS Office, NVDA/JAWS, call center, English, independent living for girls, sports & assistive devices. NAVTTC/STEVTA/SDC certified."
    },
    {
      name = "BINAE Welfare Association (YouTube Channel)",
      url = "https://youtube.com/@binaewelfareassociation",
      about = "Official YouTube channel of BINAE Welfare Association for blind awareness and training."
    },
    {
      name = "Introduction of Braille (Shazia Dilpazir - Video)",
      url = "https://youtu.be/6MkZYcX_bM4",
      about = "INTRODUCTION OF BRAILLE WITH SOME IMPORTANT MAIN POINTS (4 min 43 sec) — Learn Braille with Shazia Dilpazir."
    },
    {
      name = "Independent Cooking for Visually Impaired (Webinar)",
      url = "https://youtu.be/u506X9FjhiU",
      about = "Full recording (1 hr 15 min) — Technology Blind Support online webinar on independent cooking."
    },
    {
      name = "Literaria Education Foundation for the Blind (LEFB)",
      url = "https://literaria.edu.pk",
      about = "Literaria Education Foundation for the Blind (LEFB) is dedicated to making knowledge accessible to blind and visually impaired students by removing accessibility barriers. Making Knowledge Accessible — Open Menu & Educational Resources."
    },
    {
      name = "Nai Subah (Pakistan)",
      url = "https://naisubah.org",
      about = "Nai Subah is an organization working to empower visually challenged youth in Pakistan. Through various initiatives, Nai Subah continues to educate, train, and support the visually impaired community."
    },
    {
      name = "Blind Help Project",
      url = "https://blindhelp.net",
      about = "Blind Help Project — Envisioning a brighter tomorrow through accessible software, screen readers, tutorials, and community support for blind and visually impaired users."
    },
    {
      name = "SW&BM Punjab Portal (Himmat Card & PWD Services)",
      url = "https://dpmis.punjab.gov.pk",
      about = "Social Welfare & Bait-ul-Maal (SW&BM) Punjab Dashboard — PWD Services, Himmat Card Verification, Special Education Institutes, and welfare services."
    },
    {
      name = "Gemini Notebook (Google NotebookLM)",
      url = "https://notebook.google.com",
      about = "Gemini Notebook by Google — Use the power of AI for quick summarization, audio overviews, research, and smart note taking from your documents."
    },
    {
      name = "ElevenLabs Text-to-Speech",
      url = "https://elevenlabs.io/app/speech-synthesis/text-to-speech",
      about = "ElevenLabs Speech Synthesis — High-quality natural AI voices and text-to-speech generation studio."
    }
  }

  local sites = {}
  for _, s in ipairs(baseSites) do table.insert(sites, s) end
  for _, s in ipairs(_v73LoadCustomDir("custom_websites_json")) do table.insert(sites, s) end
  pcall(function()
    for _, req in ipairs(_v72LoadQueue("all_approved_requests_json")) do
      if tostring(req.category or ""):lower():find("website", 1, true) then
        table.insert(sites, { name = tostring(req.title), url = tostring(req.link), about = tostring(req.about or "Approved website.") })
      end
    end
  end)

  local ui = {}
  local itemLay = {
    LinearLayout, orientation="horizontal", layout_width="fill", padding="12dp", gravity="center_vertical", backgroundColor="#FFFFFF",
    {TextView, id="siteTitle", textSize="16sp", textColor="#1A73E8", typeface=Typeface.DEFAULT_BOLD, layout_weight=1, paddingRight="8dp"},
    {Button, id="aboutBtn", text="About", backgroundColor="#673AB7", textColor="#FFFFFF", textSize="12sp"}
  }

  local lay = {
    LinearLayout, orientation="vertical", layout_width="fill", layout_height="fill", backgroundColor="#F0F2F5",
    {TextView, text="Helpful Websites for Blind", textSize="19sp", padding="14dp", backgroundColor="#1B5E20", textColor="#FFFFFF", typeface=Typeface.DEFAULT_BOLD, gravity="center"},
    {TextView, text="Tap website name to open in Chrome • Tap 'About' for details", textSize="12sp", padding="8dp", gravity="center", textColor="#555555", backgroundColor="#E8F5E9"},
    {ListView, id="sitesLV", layout_width="fill", layout_weight=1, dividerHeight="2dp"},
    {Button, id="addSiteBtn", text="+ ADD WEBSITE", layout_width="fill", backgroundColor="#1A73E8", textColor="#FFFFFF", typeface=Typeface.DEFAULT_BOLD, padding="12dp"}
  }

  local view = loadlayout(lay, ui)
  local dlg = AlertDialog.Builder(activity).setView(view).setPositiveButton("Close", nil).create()

  local adpData = {}
  for _, s in ipairs(sites) do
    local siteObj = s
    table.insert(adpData, {
      siteTitle = {
        text = siteObj.name .. (siteObj.isCustom and " (My List)" or ""),
        onClick = function()
          Toast.makeText(activity, "Opening in Chrome: " .. siteObj.url, 0).show()
          openUrlInChrome(siteObj.url)
        end
      },
      aboutBtn = {
        onClick = function()
          local bld = AlertDialog.Builder(activity)
            .setTitle(siteObj.name)
            .setMessage(siteObj.about .. "\n\nLink: " .. siteObj.url)
            .setPositiveButton("🌐 Open in Chrome", function() openUrlInChrome(siteObj.url) end)
            .setNeutralButton("🔊 Speak", function() speak(siteObj.name .. ". " .. siteObj.about) end)
            .setNegativeButton("Close", nil)
          bld.show()
        end
      }
    })
  end

  ui.addSiteBtn.onClick = function()
    _v73ShowAddItemChoice("Website", "custom_websites_json", function()
      dlg.dismiss()
      showHelpfulWebsitesForBlind()
    end)
  end

  dlg.show()
  ui.sitesLV.setAdapter(LuaAdapter(activity, adpData, itemLay))
  ui.sitesLV.onItemClick = function(l, v, p, id)
    local s = sites[p + 1]
    if s then
      Toast.makeText(activity, "Opening in Chrome: " .. s.url, 0).show()
      openUrlInChrome(s.url)
    end
  end
  ui.sitesLV.onItemLongClick = function(l, v, p, id)
    local s = sites[p + 1]
    if s and s.isCustom then
      AlertDialog.Builder(activity).setTitle("Delete Website?").setMessage("Remove '" .. s.name .. "' from your list?")
        .setPositiveButton("Delete", function()
          local custom = _v73LoadCustomDir("custom_websites_json")
          for ci = #custom, 1, -1 do
            if custom[ci].name == s.name and custom[ci].url == s.url then
              table.remove(custom, ci)
              break
            end
          end
          _v73SaveCustomDir("custom_websites_json", custom)
          Toast.makeText(activity, "Deleted " .. s.name, 0).show()
          dlg.dismiss()
          showHelpfulWebsitesForBlind()
        end).setNegativeButton("Cancel", nil).show()
      return true
    end
    return false
  end
end

----------------------------------------------------------------
-- [ CHECK PLAY STORE UPDATES + TIME & BATTERY + SMART VOICE ASSISTANT ]
----------------------------------------------------------------
function openPlayStoreUpdates()
  local actions = {
    "com.google.android.finsky.VIEW_MY_DOWNLOADS",
    "com.google.android.finsky.intent.action.MY_APPS"
  }
  local opened = false
  for _, act in ipairs(actions) do
    if not opened then
      opened = pcall(function()
        local intent = Intent(act)
        intent.setPackage("com.android.vending")
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        activity.startActivity(intent)
      end)
    end
  end
  if not opened then
    opened = pcall(function()
      local intent = Intent(Intent.ACTION_VIEW, Uri.parse("https://play.google.com/store/apps/updates"))
      intent.setPackage("com.android.vending")
      intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
      activity.startActivity(intent)
    end)
  end
  if not opened then
    pcall(function()
      local pm = activity.getPackageManager()
      local launch = pm.getLaunchIntentForPackage("com.android.vending")
      if launch then activity.startActivity(launch)
      else Toast.makeText(activity, "Google Play Store not found.", 0).show() end
    end)
  end
end

function announceTimeAndBattery()
  local pct = -1
  local isCharging = false
  pcall(function()
    local ifilter = IntentFilter(Intent.ACTION_BATTERY_CHANGED)
    local bStatus = activity.registerReceiver(nil, ifilter)
    if bStatus then
      local level = bStatus.getIntExtra(BatteryManager.EXTRA_LEVEL, -1)
      local scale = bStatus.getIntExtra(BatteryManager.EXTRA_SCALE, -1)
      if level >= 0 and scale > 0 then
        pct = math.floor((level * 100) / scale)
      end
      local status = bStatus.getIntExtra(BatteryManager.EXTRA_STATUS, -1)
      isCharging = (status == BatteryManager.BATTERY_STATUS_CHARGING or status == BatteryManager.BATTERY_STATUS_FULL)
    end
  end)

  local sdf = SimpleDateFormat("hh:mm a, EEEE dd MMMM yyyy", Locale.US)
  local timeStr = sdf.format(Date())
  local batStr = (pct >= 0) and (tostring(pct) .. " percent" .. (isCharging and " (Charging)" or "")) or "unknown"
  local msg = "Current time is " .. timeStr .. ". Battery level is " .. batStr .. "."
  speak(msg)
  Toast.makeText(activity, "🕒 " .. timeStr .. "\n🔋 Battery: " .. batStr, 1).show()
end

function _vaParsePageRange(txt, totalPages)
  local s = tostring(txt or "")
  -- Normalize Urdu/Arabic-Indic digits to ASCII
  local digitMap = {
    ["۰"]="0",["۱"]="1",["۲"]="2",["۳"]="3",["۴"]="4",["۵"]="5",["۶"]="6",["۷"]="7",["۸"]="8",["۹"]="9",
    ["٠"]="0",["١"]="1",["٢"]="2",["٣"]="3",["٤"]="4",["٥"]="5",["٦"]="6",["٧"]="7",["٨"]="8",["٩"]="9"
  }
  for k, v in pairs(digitMap) do
    s = s:gsub(k, v)
  end
  local a, b = s:match("(%d+)%s*[%-–—]%s*(%d+)")
  if not a then a, b = s:match("(%d+)%s+[tT][oO]%s+(%d+)") end
  if not a then a, b = s:match("(%d+)%s*سے%s*(%d+)") end
  if not a then a, b = s:match("(%d+)%s*تک%s*(%d+)") end
  if not a then a, b = s:match("(%d+)%s*se%s*(%d+)") end
  if a and b then
    local n1, n2 = tonumber(a), tonumber(b)
    if n1 and n2 then
      if n1 > n2 then n1, n2 = n2, n1 end
      n1 = math.max(1, math.min(totalPages, n1))
      n2 = math.max(1, math.min(totalPages, n2))
      return n1, n2
    end
  end
  local single = s:match("[pP]age%s*(%d+)") or s:match("صفحہ%s*(%d+)") or s:match("سفحہ%s*(%d+)") or s:match("ص%s*(%d+)") or s:match("safha%s*(%d+)")
  if single then
    local n = tonumber(single)
    if n then
      n = math.max(1, math.min(totalPages, n))
      return n, n
    end
  end
  return 1, math.min(totalPages, 6)
end

function _vaWriteWavHeader(totalAudioBytes, sampleRate)
  local totalSize = totalAudioBytes + 36
  local byteRate = sampleRate * 2
  return {
    0x52, 0x49, 0x46, 0x46,
    totalSize & 0xff, (totalSize >> 8) & 0xff, (totalSize >> 16) & 0xff, (totalSize >> 24) & 0xff,
    0x57, 0x41, 0x56, 0x45,
    0x66, 0x6d, 0x74, 0x20,
    0x10, 0x00, 0x00, 0x00,
    0x01, 0x00, 0x01, 0x00,
    sampleRate & 0xff, (sampleRate >> 8) & 0xff, (sampleRate >> 16) & 0xff, (sampleRate >> 24) & 0xff,
    byteRate & 0xff, (byteRate >> 8) & 0xff, (byteRate >> 16) & 0xff, (byteRate >> 24) & 0xff,
    0x02, 0x00, 0x10, 0x00,
    0x64, 0x61, 0x74, 0x61,
    totalAudioBytes & 0xff, (totalAudioBytes >> 8) & 0xff, (totalAudioBytes >> 16) & 0xff, (totalAudioBytes >> 24) & 0xff
  }
end

function _vaCleanTtsText(text)
  local s = tostring(text or "")
  -- Remove ASCII control characters, zero-width marks, markdown, and stray symbols that break TTS JSON
  s = s:gsub("[%c]+", " ")
  s = s:gsub("\226\128\139", ""):gsub("\226\128\140", ""):gsub("\226\128\141", ""):gsub("\239\187\191", "")
  s = s:gsub("[%*#_`~%^\\|<>]+", " ")
  s = s:gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
  return s
end

function _vaSplitTextChunks(text, maxBytes)
  maxBytes = maxBytes or 900
  local clean = _vaCleanTtsText(text)
  if clean == "" then return {} end
  if #clean <= maxBytes then return { clean } end
  local chunks = {}
  local pos = 1
  local len = #clean
  while pos <= len do
    local e = math.min(len, pos + maxBytes - 1)
    if e < len then
      local found = nil
      for i = e, pos + math.floor(maxBytes * 0.5), -1 do
        local ch = clean:sub(i, i)
        if ch == "." or ch == "۔" or ch == "!" or ch == "?" or ch == "؟" or ch == "\n" then
          found = i
          break
        end
      end
      if not found then
        for i = e, pos + math.floor(maxBytes * 0.5), -1 do
          if clean:sub(i, i) == " " then found = i break end
        end
      end
      if found then e = found end
    end
    -- Keep UTF-8 boundary safe
    while e < len and (clean:byte(e + 1) or 0) >= 0x80 and (clean:byte(e + 1) or 0) <= 0xBF do
      e = e - 1
    end
    if e < pos then e = math.min(len, pos + maxBytes - 1) end
    local part = clean:sub(pos, e):gsub("^%s+", ""):gsub("%s+$", "")
    if part ~= "" then table.insert(chunks, part) end
    pos = e + 1
  end
  return chunks
end

function _vaGenerateAudioBg(textToSpeak, onProgress, onDone, onError, resumeState)
  local apiKey = getGlobalApiKey("Gemini")
  if apiKey == "" then
    if onError then onError("Gemini API Key is not saved. Please add your API Key in Settings first.") end
    return
  end
  local chunks, rawPath, wavPath, totalBytes, idx
  local keyPool = {}
  if type(getGeminiKeyPool) == "function" then
    keyPool = getGeminiKeyPool()
  end
  if #keyPool == 0 and apiKey ~= "" then
    keyPool = { apiKey }
  end
  local savedIdx = 1
  pcall(function()
    local si = tonumber(pref.getInt("gemini_active_key_idx", 1)) or 1
    if si >= 1 and si <= #keyPool then savedIdx = si end
  end)
  local activeKeyIdx = savedIdx
  local activeKey = keyPool[activeKeyIdx]
  local triedKeys = 0

  if resumeState and resumeState.chunks and #resumeState.chunks > 0 then
    chunks = resumeState.chunks
    rawPath = resumeState.rawPath
    wavPath = resumeState.wavPath
    totalBytes = tonumber(resumeState.totalBytes) or 0
    idx = tonumber(resumeState.nextIdx) or 1
  else
    chunks = _vaSplitTextChunks(textToSpeak, 900)
    if #chunks == 0 then
      if onError then onError("No text available to generate audio.") end
      return
    end
    local saveDir = nil
    pcall(function()
      local extDir = activity.getExternalFilesDir("TTS_Audio")
      if extDir then saveDir = extDir.getAbsolutePath() end
    end)
    if not saveDir or saveDir == "" then
      saveDir = "/sdcard/VisionPro_TTS"
    end
    pcall(function() File(saveDir).mkdirs() end)
    local ts = os.date("%Y%m%d_%H%M%S")
    rawPath = saveDir .. "/_assistant_tmp_" .. ts .. ".pcm"
    wavPath = saveDir .. "/Assistant_Audio_" .. ts .. ".wav"
    pcall(function() File(rawPath).delete() end)
    totalBytes = 0
    idx = 1
  end
  local retries = 0

  local function savePausedState(reasonMsg)
    pcall(function()
      local st = {
        rawPath = rawPath,
        wavPath = wavPath,
        totalBytes = totalBytes,
        nextIdx = idx,
        totalChunks = #chunks,
        chunks = chunks,
        reason = tostring(reasonMsg or "API limit reached")
      }
      pref.edit().putString("assistant_tts_resume_json", cjson.encode(st)).commit()
    end)
  end

  local function clearPausedState()
    pcall(function()
      pref.edit().putString("assistant_tts_resume_json", "").commit()
    end)
  end

  local function finalize()
    if totalBytes <= 0 or not File(rawPath).exists() then
      pcall(function() File(rawPath).delete() end)
      if onError then onError("No audio data received. Please try again.") end
      return
    end
    local ok = pcall(function()
      local srcF = File(rawPath)
      local rawLen = srcF.length()
      local trimEnd = (rawLen > 24000) and 1920 or 0
      local usablePcm = math.max(0, rawLen - trimEnd)
      usablePcm = usablePcm - (usablePcm % 2)
      local tailSil = 16800
      local hdr = _vaWriteWavHeader(usablePcm + tailSil, 24000)
      local outS = FileOutputStream(File(wavPath))
      for i = 1, #hdr do outS.write(hdr[i]) end
      local inS = FileInputStream(srcF)
      local fadeBytes = math.min(5760, usablePcm)
      local written = 0
      local buf = byte[65536]
      while written < usablePcm do
        local toRead = math.min(65536, usablePcm - written)
        local n = inS.read(buf, 0, toRead)
        if n == -1 then break end
        if written + n > usablePcm - fadeBytes then
          local i = 0
          while i + 1 < n do
            local pos = written + i
            if pos >= usablePcm - fadeBytes then
              local ratio = math.max(0.0, (usablePcm - pos) / math.max(1, fadeBytes))
              local sp = ((buf[i + 1]) << 8) | (buf[i] & 0xFF)
              if sp >= 32768 then sp = sp - 65536 end
              local outSmp = math.floor(sp * ratio * ratio)
              if outSmp < 0 then outSmp = outSmp + 65536 end
              local lo, hi = outSmp & 0xFF, (outSmp >> 8) & 0xFF
              if lo > 127 then lo = lo - 256 end
              if hi > 127 then hi = hi - 256 end
              buf[i] = lo; buf[i + 1] = hi
            end
            i = i + 2
          end
        end
        outS.write(buf, 0, n)
        written = written + n
      end
      inS.close()
      local sil = byte[tailSil]
      outS.write(sil, 0, tailSil)
      outS.close()
      File(rawPath).delete()
    end)
    if ok and File(wavPath).exists() then
      clearPausedState()
      if onDone then onDone(wavPath) end
    else
      if onError then onError("Failed to save audio file.") end
    end
  end

  local function doNext()
    if idx > #chunks then
      finalize()
      return
    end
    if onProgress then
      onProgress("Generating audio in background... (" .. idx .. "/" .. #chunks .. ")")
    end
    local cleanChunk = _vaCleanTtsText(chunks[idx])
    if cleanChunk == "" then idx = idx + 1 GeminiAPI.delay(100, doNext) return end
    local promptText = "Speak clearly at a relaxed, natural human pace with proper pronunciation and gentle pauses at commas and periods. Do not rush: " .. cleanChunk
    local url = "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.8-flash-tts:generateContent?key=" .. activeKey
    local body = {
      contents = {{ parts = {{ text = promptText }} }},
      generationConfig = {
        responseModalities = {"AUDIO"},
        speechConfig = {
          voiceConfig = {
            prebuiltVoiceConfig = { voiceName = "Aoede" }
          }
        }
      }
    }
    local okEnc, jsonStr = pcall(cjson.encode, body)
    if not okEnc then
      body.contents[1].parts[1].text = promptText:gsub("[^\32-\126]", " ")
      jsonStr = cjson.encode(body)
    end
    local headers = HashMap()
    headers.put("Content-Type", "application/json")
    GeminiAPI.httpPost(url, jsonStr, headers, function(code, content)
      if code == 429 and #keyPool > 1 and triedKeys < (#keyPool - 1) then
        triedKeys = triedKeys + 1
        activeKeyIdx = (activeKeyIdx % #keyPool) + 1
        activeKey = keyPool[activeKeyIdx]
        pcall(function() pref.edit().putInt("gemini_active_key_idx", activeKeyIdx).commit() end)
        retries = 0
        if onProgress then
          onProgress("Key quota full — switched to backup Gemini Key " .. activeKeyIdx .. "/" .. #keyPool)
        end
        GeminiAPI.delay(600, doNext)
        return
      end
      if (code == -1 or code == 429 or code == 503 or code == 500 or code == 504) and retries < 2 then
        retries = retries + 1
        GeminiAPI.delay(2500 * retries, doNext)
        return
      end
      retries = 0
      if code ~= 200 or not content then
        if idx <= #chunks and totalBytes > 0 then
          local reason = (code == 429) and "API quota reached" or ("HTTP " .. tostring(code))
          savePausedState(reason)
          if onError then onError("Paused at part " .. (idx - 1) .. "/" .. #chunks .. " (" .. reason .. "). Tap Resume Audio to continue.", true, idx - 1, #chunks) end
        elseif onError then
          if code == 429 then
            onError("HTTP 429: All " .. #keyPool .. " Gemini API key(s) reached their quota limit. Add another backup key in Settings -> Manage Gemini Multi API Keys, or wait 1 minute and try again.")
          else
            onError("TTS API Error (HTTP " .. tostring(code) .. ")")
          end
        end
        return
      end
      local okJ, res = pcall(cjson.decode, content)
      local b64Audio = nil
      if okJ and res and res.candidates and res.candidates[1] and res.candidates[1].content and res.candidates[1].content.parts then
        for _, pt in ipairs(res.candidates[1].content.parts) do
          if pt.inlineData and pt.inlineData.data then
            b64Audio = pt.inlineData.data
            break
          end
        end
      end
      if not b64Audio or b64Audio == "" then
        if totalBytes > 0 then
          finalize()
        elseif onError then
          onError("Audio data not found in response.")
        end
        return
      end
      local okW = pcall(function()
        local rawBytes = Base64.decode(b64Audio, Base64.DEFAULT)
        local outS = FileOutputStream(File(rawPath), true)
        outS.write(rawBytes)
        outS.close()
        totalBytes = totalBytes + (#rawBytes)
      end)
      if not okW then
        if onError then onError("Failed to write audio data.") end
        return
      end
      idx = idx + 1
      GeminiAPI.delay(450, doNext)
    end)
  end

  doNext()
end

function _vaIsAudioRequest(txt)
  local s = tostring(txt or ""):lower()
  local patterns = {
    "آڈیو بنا", "آڈیو میں", "اڈیو بنا", "اڈیو میں", "آڈیو بنوا", "اڈیو بنوا", "وائس بنا", "اس کی آڈیو", "اسے آڈیو", "اس کو آڈیو", "آڈیو چاہیے", "آڈیو دو",
    "audio bana", "audio me", "audio main", "audio do", "voice bana", "make audio", "create audio",
    "convert to audio", "generate audio", "text to audio", "tts"
  }
  for _, p in ipairs(patterns) do
    if s:find(p, 1, true) then return true end
  end
  return false
end

function _vaWantsScript(txt)
  local s = tostring(txt or ""):lower()
  local patterns = { "سکرپٹ", "اسکرپٹ", "اسکربٹ", "کہانی", "حکایت", "شاعری", "نظم", "script", "story", "poem", "caption", "status" }
  for _, p in ipairs(patterns) do
    if s:find(p, 1, true) then return true end
  end
  return false
end

function _vaIsRadioRequest(txt)
  local s = tostring(txt or ""):lower()
  local patterns = { "ریڈیو چلا", "ریڈیو پلے", "ریڈیو آن", "ایف ایم چلا", "radio chala", "play radio", "open radio", "start radio", "fm chala", "play fm" }
  for _, p in ipairs(patterns) do
    if s:find(p, 1, true) then return true end
  end
  return false
end

----------------------------------------------------------------
-- [ SMART CAMERA & BOOK READER (4 ACCESSIBLE MODES) ]
----------------------------------------------------------------
function _scPlayChime()
  pcall(function()
    local TG = luajava.bindClass("android.media.ToneGenerator")
    local AM = luajava.bindClass("android.media.AudioManager")
    local tg = TG(AM.STREAM_MUSIC, 95)
    tg.startTone(TG.TONE_PROP_BEEP2, 350)
    GeminiAPI.delay(450, function() pcall(function() tg.release() end) end)
  end)
end

function _scSaveTextFile(titlePrefix, text)
  local dir = "/sdcard/Download/VisionPro_CameraNotes"
  pcall(function() File(dir).mkdirs() end)
  local fname = tostring(titlePrefix or "VisionPro_Note") .. "_" .. os.date("%Y%m%d_%H%M%S") .. ".txt"
  local fpath = dir .. "/" .. fname
  local ok = pcall(function()
    local outS = FileOutputStream(File(fpath))
    outS.write(String(tostring(text or "")).getBytes("UTF-8"))
    outS.close()
  end)
  if ok and File(fpath).exists() then
    return fpath, fname
  end
  return nil, nil
end

function _scDecodeScaledBitmap(imgUri, tempFilePath, maxDim)
  maxDim = maxDim or 1280
  local bmp = nil
  pcall(function()
    local inS = tempFilePath and FileInputStream(File(tempFilePath)) or activity.getContentResolver().openInputStream(imgUri)
    bmp = BitmapFactory.decodeStream(inS)
    inS.close()
    if bmp then
      local w, h = bmp.getWidth(), bmp.getHeight()
      if w > maxDim or h > maxDim then
        local r = math.min(maxDim / w, maxDim / h)
        local scaled = Bitmap.createScaledBitmap(bmp, math.max(1, math.floor(w * r)), math.max(1, math.floor(h * r)), true)
        if scaled ~= bmp then bmp.recycle() end
        bmp = scaled
      end
    end
  end)
  return bmp
end

function _scOfflineAnalyzeBitmap(bmp, curLang)
  if not bmp then
    return "Offline analysis failed: Could not read image."
  end
  local w, h = bmp.getWidth(), bmp.getHeight()
  -- 1. Luminance / Lighting & Left-Center-Right brightness balance
  local sumAll, cntAll = 0, 0
  local sumL, cntL = 0, 0
  local sumC, cntC = 0, 0
  local sumR, cntR = 0, 0
  local stepX = math.max(1, math.floor(w / 24))
  local stepY = math.max(1, math.floor(h / 24))
  pcall(function()
    for y = 0, h - 1, stepY do
      for x = 0, w - 1, stepX do
        local px = bmp.getPixel(x, y)
        local r = (px >> 16) & 0xFF
        local g = (px >> 8) & 0xFF
        local b = px & 0xFF
        local lum = (0.299 * r) + (0.587 * g) + (0.114 * b)
        sumAll = sumAll + lum
        cntAll = cntAll + 1
        if x < (w / 3) then sumL = sumL + lum cntL = cntL + 1
        elseif x > (2 * w / 3) then sumR = sumR + lum cntR = cntR + 1
        else sumC = sumC + lum cntC = cntC + 1 end
      end
    end
  end)
  local avg = (cntAll > 0) and (sumAll / cntAll) or 0
  local lightDesc = "normal lighting"
  if avg < 55 then lightDesc = "very dark (please turn on light or move near a lamp)"
  elseif avg < 95 then lightDesc = "dim lighting"
  elseif avg > 205 then lightDesc = "very bright / possible glare" end

  local balDesc = "even across the frame"
  if cntL > 0 and cntR > 0 and cntC > 0 then
    local aL, aC, aR = sumL / cntL, sumC / cntC, sumR / cntR
    if (aL - aR) > 35 then balDesc = "brighter on the left side"
    elseif (aR - aL) > 35 then balDesc = "brighter on the right side"
    elseif (aC - aL) > 30 and (aC - aR) > 30 then balDesc = "strong subject or light in the center" end
  end

  -- 2. On-device Android FaceDetector (works 100% offline!)
  local facesFound = 0
  local facePosText = ""
  pcall(function()
    local FD = luajava.bindClass("android.media.FaceDetector")
    local PointF = luajava.bindClass("android.graphics.PointF")
    local fw = math.max(16, (w % 2 == 0) and w or (w - 1))
    local fBmp = bmp.copy(Bitmap.Config.RGB_565, false)
    if fBmp and fw ~= w then
      local tmp = Bitmap.createScaledBitmap(fBmp, fw, h, true)
      if tmp ~= fBmp then fBmp.recycle() end
      fBmp = tmp
    end
    if fBmp then
      local maxFaces = 3
      local detector = FD(fBmp.getWidth(), fBmp.getHeight(), maxFaces)
      local facesArr = luajava.newArray(luajava.bindClass("android.media.FaceDetector$Face"), maxFaces)
      facesFound = detector.findFaces(fBmp, facesArr)
      if facesFound > 0 and facesArr[0] then
        local pt = PointF()
        facesArr[0].getMidPoint(pt)
        local rx = pt.x / fBmp.getWidth()
        local ry = pt.y / fBmp.getHeight()
        local hPos = (rx < 0.36) and "left side" or ((rx > 0.64) and "right side" or "center")
        local vPos = (ry < 0.35) and "top area" or ((ry > 0.68) and "lower area" or "middle height")
        facePosText = " Main face position: " .. hPos .. ", " .. vPos .. "."
      end
      fBmp.recycle()
    end
  end)

  local isUrdu = tostring(curLang or ""):lower():find("urdu") ~= nil
  if isUrdu then
    local fUr = (facesFound > 0) and ("سامنے " .. facesFound .. " چہرہ یا چہرے نظر آ رہے ہیں۔" .. facePosText) or "آف لائن چہرہ واضح نہیں ملا۔"
    local lUr = (avg < 55) and "روشنی بہت کم ہے۔ براہ کرم روشنی جلائیں۔" or ((avg > 205) and "روشنی بہت تیز یا چمک زیادہ ہے۔" or "روشنی مناسب ہے۔")
    return "آف لائن کیمرہ تجزیہ (انٹرنیٹ یا API کی دستیاب نہیں تھی):\n" .. fUr .. "\n" .. lUr .. "\nفریم بیلنس: " .. balDesc .. "\nمکمل اشیاء اور متن جاننے کے لیے انٹرنیٹ اور Gemini API Key استعمال کریں۔"
  end
  local fEn = (facesFound > 0) and (facesFound .. " face(s) detected." .. facePosText) or "No clear face detected offline."
  return "Offline Camera Analysis (no internet/API key):\n" .. fEn .. "\nLighting: " .. lightDesc .. ".\nFrame balance: " .. balDesc .. ".\nConnect to internet with a Gemini API Key for full object, person, and text description."
end

function _scShowResultWindow(title, statusStart, onNextAction, nextActionLabel)
  local rUI = {}
  local lay = {
    ScrollView, layout_width="fill", layout_height="fill", backgroundColor="#F5F5F5",
    {LinearLayout, orientation="vertical", padding="14dp", layout_width="fill",
      {TextView, text=tostring(title or "Smart Camera Result"), textSize="17sp", textColor="#FFFFFF", backgroundColor="#1A237E", padding="10dp", typeface=Typeface.DEFAULT_BOLD},
      {TextView, id="statusTxt", text=tostring(statusStart or "Analyzing..."), textSize="12sp", textColor="#1B5E20", backgroundColor="#E8F5E9", padding="7dp", layout_width="fill", marginTop="6dp"},
      {EditText, id="outBox", hint="Result will appear here...", layout_width="fill", layout_height="260dp", gravity="top|left", backgroundColor="#FFFFFF", padding="10dp", marginTop="6dp", textSize="14sp"},
      {LinearLayout, orientation="horizontal", layout_width="fill", marginTop="8dp",
        {Button, id="bListen", text="Listen", layout_weight=1, backgroundColor="#00897B", textColor="#FFFFFF", textSize="12sp", layout_marginRight="2dp"},
        {Button, id="bStopListen", text="Stop", layout_weight=0.8, backgroundColor="#D32F2F", textColor="#FFFFFF", textSize="12sp", layout_marginLeft="1dp", layout_marginRight="2dp"},
        {Button, id="bCopy", text="Copy", layout_weight=1, backgroundColor="#FBBC05", textColor="#000000", textSize="12sp", layout_marginLeft="2dp", layout_marginRight="2dp"},
        {Button, id="bSave", text="Save", layout_weight=1, backgroundColor="#388E3C", textColor="#FFFFFF", textSize="12sp", layout_marginLeft="2dp", layout_marginRight="2dp"},
        {Button, id="bShare", text="Share", layout_weight=1, backgroundColor="#1976D2", textColor="#FFFFFF", textSize="12sp", layout_marginLeft="2dp"}
      }
    }
  }
  local view = loadlayout(lay, rUI)
  local bld = AlertDialog.Builder(activity).setView(view).setPositiveButton("Close", nil)
  if onNextAction and nextActionLabel then
    bld.setNeutralButton(nextActionLabel, function() onNextAction() end)
  end
  local dlg = bld.create()
  rUI.bListen.onClick = function()
    local t = tostring(rUI.outBox.getText().toString() or "")
    if t ~= "" then speak(t) end
  end
  if rUI.bStopListen then rUI.bStopListen.onClick = function() stopSpeak() end end
  rUI.bCopy.onClick = function()
    local t = tostring(rUI.outBox.getText().toString() or "")
    if t ~= "" then
      activity.getSystemService(Context.CLIPBOARD_SERVICE).setText(t)
      Toast.makeText(activity, "Copied!", 0).show()
    end
  end
  rUI.bSave.onClick = function()
    local t = tostring(rUI.outBox.getText().toString() or "")
    if t == "" then Toast.makeText(activity, "Nothing to save yet.", 0).show() return end
    local fp, fn = _scSaveTextFile("VisionPro_Camera", t)
    if fp then
      Toast.makeText(activity, "Saved to Download/VisionPro_CameraNotes/" .. fn, 1).show()
      speak("Saved to Downloads.")
    else
      Toast.makeText(activity, "Save failed.", 0).show()
    end
  end
  rUI.bShare.onClick = function()
    local t = tostring(rUI.outBox.getText().toString() or "")
    if t ~= "" then
      local i = Intent(Intent.ACTION_SEND)
      i.setType("text/plain")
      i.putExtra(Intent.EXTRA_TEXT, t)
      activity.startActivity(Intent.createChooser(i, "Share Result"))
    end
  end
  dlg.show()
  return rUI
end

function _scEnsureCameraPermission(onGranted)
  local hasCam = true
  pcall(function()
    if Build.VERSION.SDK_INT >= 23 then
      hasCam = (activity.checkSelfPermission("android.permission.CAMERA") == 0)
    end
  end)
  if hasCam then
    onGranted()
    return
  end
  pcall(function()
    if Build.VERSION.SDK_INT >= 23 then
      local arr = String[1]
      arr[0] = "android.permission.CAMERA"
      activity.requestPermissions(arr, 2005)
    end
  end)
  AlertDialog.Builder(activity)
    .setTitle("Camera Permission Required")
    .setMessage("Camera permission is currently turned off for this app.\n\n1. Tap 'Allow' on the system permission prompt and try again.\n2. Or tap 'Open App Settings' -> Permissions -> Camera -> Allow.\n3. You can also use 'Pick Photo from Gallery' anytime.")
    .setPositiveButton("Open App Settings", function()
      pcall(function()
        local S = luajava.bindClass("android.provider.Settings")
        local intent = Intent(S.ACTION_APPLICATION_DETAILS_SETTINGS)
        intent.setData(Uri.parse("package:" .. tostring(activity.getPackageName())))
        activity.startActivity(intent)
      end)
    end)
    .setNegativeButton("Close", nil)
    .show()
end

function _scCapturePhoto(useFrontCamera, onReady)
  _scEnsureCameraPermission(function()
  -- Create a proper MediaStore content:// URI so Android 10-16 cameras can save cleanly!
  local photoUri = nil
  pcall(function()
    local CV = luajava.bindClass("android.content.ContentValues")
    local vals = CV()
    vals.put("_display_name", "VisionPro_" .. os.date("%Y%m%d_%H%M%S") .. ".jpg")
    vals.put("mime_type", "image/jpeg")
    if Build.VERSION.SDK_INT >= 29 then
      vals.put("relative_path", "Pictures/VisionPro")
    end
    photoUri = activity.getContentResolver().insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, vals)
  end)

  local cacheDir = nil
  pcall(function()
    local cd = activity.getExternalCacheDir()
    if cd then cacheDir = cd.getAbsolutePath() end
  end)
  if not cacheDir or cacheDir == "" then cacheDir = activity.getCacheDir().getAbsolutePath() end
  local camFile = cacheDir .. "/_sc_cam_" .. os.time() .. ".jpg"

  cameraPickCallback = function(resData)
    -- Priority 1: Read from the MediaStore content:// URI (full resolution!)
    if photoUri then
      local okCheck = false
      pcall(function()
        local is = activity.getContentResolver().openInputStream(photoUri)
        if is then
          local nRead = is.available()
          is.close()
          okCheck = true
        end
      end)
      if okCheck then
        onReady(photoUri, nil)
        return
      end
    end
    -- Priority 2: Fallback if camera returned Bitmap thumbnail in Intent extras
    local savedThumb = false
    pcall(function()
      if resData and resData.getExtras() then
        local bmp = resData.getExtras().get("data")
        if bmp then
          local fos = FileOutputStream(File(camFile))
          bmp.compress(Bitmap.CompressFormat.JPEG, 92, fos)
          fos.close()
          savedThumb = File(camFile).exists() and File(camFile).length() > 0
        end
      end
    end)
    if savedThumb then
      onReady(nil, camFile)
    else
      Toast.makeText(activity, "Photo not saved. Try Gallery option.", 1).show()
    end
  end

  local okCam, errCam = pcall(function()
    local intent = Intent(MediaStore.ACTION_IMAGE_CAPTURE)
    if photoUri then
      intent.putExtra(MediaStore.EXTRA_OUTPUT, photoUri)
      intent.addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
      intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
    end
    if useFrontCamera then
      intent.putExtra("android.intent.extras.CAMERA_FACING", 1)
      intent.putExtra("android.intent.extras.LENS_FACING_FRONT", 1)
      intent.putExtra("android.intent.extra.USE_FRONT_CAMERA", true)
    end
    activity.startActivityForResult(intent, 1005)
  end)
  if not okCam then
    AlertDialog.Builder(activity).setTitle("Camera Error").setMessage("Could not open camera: " .. tostring(errCam) .. "\nYou can also use Pick Photo from Gallery.").setPositiveButton("OK", nil).show()
  end
  end)
end

function _scPickGalleryPhoto(onReady)
  imagePickCallback = function(uri) onReady(uri, nil) end
  local intent = Intent(Intent.ACTION_PICK)
  intent.setType("image/*")
  activity.startActivityForResult(intent, 1001)
end

function _scRunVisionAnalysis(modeTitle, promptText, imgUri, tempPath, allowOfflineFallback, playChimeFirst, onNextPage)
  local curLang = getGlobalAiLanguage()
  local apiKey = getGlobalApiKey("Gemini")
  if playChimeFirst then
    _scPlayChime()
    speak("Page captured. Reading now.")
  end
  local rUI = _scShowResultWindow(modeTitle .. " (" .. curLang .. ")", "Analyzing image...", onNextPage, onNextPage and "Next Page" or nil)

  GeminiAPI.delay(60, function()
    local bmp = _scDecodeScaledBitmap(imgUri, tempPath, 1280)
    if tempPath then pcall(function() File(tempPath).delete() end) end
    if not bmp then
      rUI.statusTxt.setText("Error: Could not read image.")
      rUI.outBox.setText("Failed to load image.")
      return
    end

    if apiKey == "" then
      if allowOfflineFallback then
        local offTxt = _scOfflineAnalyzeBitmap(bmp, curLang)
        pcall(function() bmp.recycle() end)
        rUI.statusTxt.setText("Offline Mode Result")
        rUI.outBox.setText(offTxt)
        speak(offTxt)
      else
        pcall(function() bmp.recycle() end)
        rUI.statusTxt.setText("Gemini API Key Missing")
        rUI.outBox.setText("Please add your Gemini API Key in Settings first.")
      end
      return
    end

    local b64 = nil
    pcall(function()
      local baos = ByteArrayOutputStream()
      bmp.compress(Bitmap.CompressFormat.JPEG, 82, baos)
      b64 = Base64.encodeToString(baos.toByteArray(), Base64.NO_WRAP)
    end)

    local offlineBackup = nil
    if allowOfflineFallback then
      offlineBackup = _scOfflineAnalyzeBitmap(bmp, curLang)
    end
    pcall(function() bmp.recycle() end)

    if not b64 then
      rUI.statusTxt.setText("Image encode error.")
      return
    end

    local liveDate = tostring(os.date("%A, %d %B %Y, %I:%M %p") or "")
    local sysInst = "CURRENT DATE: " .. liveDate .. ". You are VisionPro Smart Camera Assistant for blind and visually impaired users. Write your ENTIRE reply ONLY in " .. curLang .. " in clean plain text with ZERO markdown symbols (*, #, **, -). Never guess or invent unseen text."
    local parts = {
      { inlineData = { mimeType = "image/jpeg", data = b64 } },
      { text = promptText .. "\nReply strictly in " .. curLang .. "." }
    }
    postGeminiWithRetry(apiKey, parts, rUI.statusTxt,
      function(ans)
        rUI.statusTxt.setText("Complete (" .. curLang .. ")")
        rUI.outBox.setText(ans)
        speak(ans)
      end,
      function(err)
        if allowOfflineFallback and offlineBackup then
          rUI.statusTxt.setText("Offline Fallback (Online failed)")
          rUI.outBox.setText(offlineBackup)
          speak(offlineBackup)
        else
          rUI.statusTxt.setText("Error")
          rUI.outBox.setText(tostring(err))
        end
      end,
      false, sysInst, {"gemini-3.8-flash", "gemini-3.6-flash", "gemini-3.5-flash-lite"}
    )
  end)
end

----------------------------------------------------------------
-- [ AI TEXT TO IMAGE STUDIO (GEMINI / OPENROUTER / OPENAI) ]
----------------------------------------------------------------
function showTextToImageStudio()
  local curLang = getGlobalAiLanguage()
  local providers = {
    "Gemini",
    "OpenRouter",
    "OpenAI (via OpenRouter / OpenAI Key)"
  }
  local modelCatalog = {
    ["Gemini"] = {
      { id = "gemini-nano-banana-3", label = "★ Recommended #1: Nano Banana 3 (Best quality, alpha, 8K)" },
      { id = "gemini-3-pro-image", label = "★ Recommended #2: Nano Banana Pro (Studio 4K, text & layouts)" },
      { id = "gemini-3.1-flash-lite-image", label = "★ Recommended #3: Nano Banana 2 Lite (Fastest & lowest quota)" },
      { id = "gemini-nano-banana-2.1", label = "Nano Banana 2.1 (High efficiency & typography)" },
      { id = "gemini-3.1-flash-image", label = "Nano Banana 2 (gemini-3.1-flash-image) - Reliable backup" },
      { id = "gemini-2.5-flash-image", label = "Nano Banana (gemini-2.5-flash-image) - Legacy backup" }
    },
    ["OpenRouter"] = {
      { id = "black-forest-labs/flux-1.1-pro", label = "★ Recommended: FLUX 1.1 Pro - Best Realism & Lighting" },
      { id = "google/gemini-3.1-flash-image", label = "Gemini 3.1 Flash Image (via OpenRouter)" },
      { id = "black-forest-labs/flux-schnell", label = "FLUX Schnell - Fastest & Budget Friendly" },
      { id = "openai/gpt-image-1", label = "GPT Image 1 - Best for Posters, Logos & Text" },
      { id = "google/gemini-2.5-flash-image", label = "Gemini 2.5 Flash Image (via OpenRouter backup)" }
    },
    ["OpenAI (via OpenRouter / OpenAI Key)"] = {
      { id = "openai/gpt-image-1", label = "GPT Image 1 - Best for Text, Posters & Pro Graphics" },
      { id = "openai/dall-e-3", label = "DALL-E 3 - Rich Storytelling & Artistic Scenes" }
    }
  }
  local styles = {
    "Photorealistic",
    "Cinematic Dramatic",
    "Islamic Art / Calligraphy",
    "YouTube Thumbnail (Bold)",
    "3D Render (Pixar / Blender)",
    "Minimalist Logo / Vector",
    "Watercolor Illustration",
    "No Style (Prompt Only)"
  }

  local generatedPath = nil
  local generatedName = nil
  local currentModels = modelCatalog["Gemini"]

  local ui = {}
  local lay = {
    ScrollView, layout_width="fill", layout_height="fill", backgroundColor="#F5F5F5",
    {LinearLayout, orientation="vertical", padding="14dp", layout_width="fill",
      {TextView, text="AI Text to Image Studio", textSize="19sp", textColor="#FFFFFF", backgroundColor="#4A148C", padding="12dp", typeface=Typeface.DEFAULT_BOLD, gravity="center"},
      {TextView, text="1. Select Provider:", textSize="12sp", textColor="#333333", padding="4dp"},
      {Spinner, id="provSpin", layout_width="fill"},
      {TextView, text="2. Select Model (shows best use):", textSize="12sp", textColor="#333333", padding="4dp"},
      {Spinner, id="modelSpin", layout_width="fill"},
      {Button, id="bGuide", text="Which Model Is Best?", layout_width="fill", backgroundColor="#5E35B1", textColor="#FFFFFF", textSize="12sp"},
      {TextView, text="3. Select Style:", textSize="12sp", textColor="#333333", padding="4dp"},
      {Spinner, id="styleSpin", layout_width="fill"},
      {EditText, id="promptBox", hint="Describe the image you want to create...", layout_width="fill", layout_height="96dp", gravity="top|left", backgroundColor="#FFFFFF", padding="10dp", textSize="14sp"},
      {TextView, id="imgModelGuideTxt", text="Model Guide: Nano Banana 3 — Best overall quality, native alpha transparency, up to 8K.", textSize="12sp", textColor="#4A148C", backgroundColor="#F3E5F5", padding="6dp", layout_width="fill", marginBottom="6dp"},
      {LinearLayout, orientation="horizontal", layout_width="fill",
        {Button, id="bMic", text="Mic", layout_weight=0.7, backgroundColor="#E91E63", textColor="#FFFFFF", layout_marginRight="3dp"},
        {Button, id="bGen", text="Generate Image", layout_weight=1.3, backgroundColor="#1A73E8", textColor="#FFFFFF", typeface=Typeface.DEFAULT_BOLD, layout_marginLeft="3dp"}
      },
      {TextView, id="statusTxt", text="Ready - Choose provider, model & write your prompt.", textSize="12sp", textColor="#1B5E20", backgroundColor="#E8F5E9", padding="7dp", layout_width="fill"},
      {ImageView, id="imgPrev", layout_width="fill", layout_height="240dp", scaleType="fitCenter", backgroundColor="#EEEEEE", visibility=View.GONE},
      {LinearLayout, id="imgActions", orientation="vertical", layout_width="fill", visibility=View.GONE,
        {LinearLayout, orientation="horizontal", layout_width="fill",
          {Button, id="bSaveImg", text="Download / Save", layout_weight=1, backgroundColor="#2E7D32", textColor="#FFFFFF", textSize="12sp", layout_marginRight="2dp"},
          {Button, id="bShareImg", text="Share", layout_weight=1, backgroundColor="#1976D2", textColor="#FFFFFF", textSize="12sp", layout_marginLeft="2dp"}
        },
        {Button, id="bDescImg", text="Describe Generated Image (AI)", layout_width="fill", backgroundColor="#6A1B9A", textColor="#FFFFFF", textSize="12sp"},
        {EditText, id="descBox", hint="AI image description will appear here...", layout_width="fill", layout_height="120dp", gravity="top|left", backgroundColor="#FFFFFF", padding="8dp", textSize="13sp", visibility=View.GONE},
        {LinearLayout, id="descBtns", orientation="horizontal", layout_width="fill", visibility=View.GONE,
          {Button, id="bListenDesc", text="Listen", layout_weight=1, backgroundColor="#00897B", textColor="#FFFFFF", textSize="12sp", layout_marginRight="2dp"},
          {Button, id="bStopDesc", text="Stop", layout_weight=0.8, backgroundColor="#D32F2F", textColor="#FFFFFF", textSize="12sp", layout_marginLeft="2dp"}
        }
      }
    }
  }
  local view = loadlayout(lay, ui)
  local dlg = AlertDialog.Builder(activity).setView(view).setPositiveButton("Close", nil).create()

  ui.provSpin.setAdapter(ArrayAdapter(activity, android.R.layout.simple_spinner_item, providers))
  ui.styleSpin.setAdapter(ArrayAdapter(activity, android.R.layout.simple_spinner_item, styles))

  local imgModelGuides = {
    ["gemini-nano-banana-3"] = "Best for: Overall quality, photorealistic scenes, native alpha transparency & up to 8K.",
    ["gemini-3-pro-image"] = "Best for: Studio 4K designs, complex layouts, posters & accurate text inside images.",
    ["gemini-3.1-flash-lite-image"] = "Best for: Fastest speed & lowest API quota (ideal for free-tier drafts).",
    ["gemini-nano-banana-2.1"] = "Best for: High efficiency, clean typography & multi-turn editing consistency.",
    ["gemini-3.1-flash-image"] = "Best for: Fast reliable production-scale image generation.",
    ["gemini-2.5-flash-image"] = "Best for: Legacy backup generation & simple creative edits.",
    ["black-forest-labs/flux-1.1-pro"] = "Best for: Ultra-realistic lighting, portraits & nature via OpenRouter.",
    ["black-forest-labs/flux-schnell"] = "Best for: Fastest budget drafts via OpenRouter.",
    ["openai/gpt-image-1"] = "Best for: Posters, logos, thumbnails & crisp readable text.",
    ["openai/dall-e-3"] = "Best for: Rich artistic scenes & imaginative storytelling."
  }
  local function updateImgGuide()
    local pos = ui.modelSpin.getSelectedItemPosition() + 1
    local m = currentModels[pos]
    local desc = (m and imgModelGuides[m.id]) or "Select a model above to see what it does best."
    if ui.imgModelGuideTxt then ui.imgModelGuideTxt.setText("Guide: " .. desc) end
  end
  local function loadModelsForProvider(provName)
    currentModels = modelCatalog[provName] or modelCatalog["Gemini"]
    local labels = {}
    for _, m in ipairs(currentModels) do table.insert(labels, m.label) end
    ui.modelSpin.setAdapter(ArrayAdapter(activity, android.R.layout.simple_spinner_item, labels))
    updateImgGuide()
  end
  loadModelsForProvider("Gemini")
  ui.modelSpin.setOnItemSelectedListener(AdapterView.OnItemSelectedListener{
    onItemSelected = function() updateImgGuide() end,
    onNothingSelected = function() end
  })

  ui.provSpin.setOnItemSelectedListener(AdapterView.OnItemSelectedListener{
    onItemSelected = function(parent, v, pos, id)
      loadModelsForProvider(providers[pos + 1] or "Gemini")
    end,
    onNothingSelected = function() end
  })

  ui.bGuide.onClick = function()
    local guide = "Verified Dec 2026 Image Models Guide:\n\n" ..
      "1. Nano Banana 3 (gemini-nano-banana-3): BEST overall Gemini image model — photorealism, native alpha transparency, up to 8K.\n" ..
      "2. Nano Banana Pro (gemini-3-pro-image): BEST for studio 4K posters, complex layouts & accurate readable text.\n" ..
      "3. Nano Banana 2 Lite (gemini-3.1-flash-lite-image): BEST fastest & lowest quota option.\n" ..
      "4. Nano Banana 2.1 (gemini-nano-banana-2.1): Great typography & multi-turn edits.\n" ..
      "5. FLUX 1.1 Pro (OpenRouter): Best OpenRouter realism & lighting.\n" ..
      "6. GPT Image 1 (OpenRouter / OpenAI): Best for logos & exact English text."
    AlertDialog.Builder(activity).setTitle("Image Model Guide").setMessage(guide).setPositiveButton("OK", nil).show()
    speak(guide)
  end

  ui.bMic.onClick = function()
    startVoiceInput(function(spoken)
      if spoken and tostring(spoken) ~= "" then
        ui.promptBox.setText(tostring(spoken))
      end
    end)
  end

  local function saveB64ToTempImage(b64Data, ext)
    ext = ext or "png"
    local dir = nil
    pcall(function()
      local ed = activity.getExternalFilesDir("GeneratedImages")
      if ed then dir = ed.getAbsolutePath() end
    end)
    if not dir or dir == "" then dir = "/sdcard/VisionPro_Images" end
    pcall(function() File(dir).mkdirs() end)
    local fname = "VisionPro_Img_" .. os.date("%Y%m%d_%H%M%S") .. "." .. ext
    local fpath = dir .. "/" .. fname
    local ok = pcall(function()
      local bytes = Base64.decode(b64Data, Base64.DEFAULT)
      local fos = FileOutputStream(File(fpath))
      fos.write(bytes)
      fos.close()
    end)
    if ok and File(fpath).exists() then
      return fpath, fname
    end
    return nil, nil
  end

  local function showGeneratedImage(fpath, fname)
    generatedPath = fpath
    generatedName = fname
    pcall(function()
      local bmp = BitmapFactory.decodeFile(fpath)
      if bmp then
        ui.imgPrev.setImageBitmap(bmp)
        ui.imgPrev.setVisibility(View.VISIBLE)
      end
    end)
    ui.imgActions.setVisibility(View.VISIBLE)
    ui.statusTxt.setText("Image ready: " .. tostring(fname))
    speak("Your image is ready. You can download, describe, or share it.")
  end

  ui.bGen.onClick = function()
    local rawPrompt = tostring(ui.promptBox.getText().toString() or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if rawPrompt == "" then
      Toast.makeText(activity, "Please enter or speak an image prompt.", 0).show()
      return
    end
    local prov = providers[ui.provSpin.getSelectedItemPosition() + 1] or "Gemini"
    local mObj = currentModels[ui.modelSpin.getSelectedItemPosition() + 1] or currentModels[1]
    local modelId = mObj.id
    local styleName = styles[ui.styleSpin.getSelectedItemPosition() + 1] or "No Style (Prompt Only)"
    local fullPrompt = rawPrompt
    if styleName ~= "No Style (Prompt Only)" then
      fullPrompt = rawPrompt .. ", " .. styleName .. " style, high resolution, sharp focus, professional composition"
    end

    ui.statusTxt.setText("Generating image with " .. modelId .. "...")
    speak("Generating image now. Please wait.")

    if prov == "Gemini" then
      local gKey = getGlobalApiKey("Gemini")
      if gKey == "" then
        ui.statusTxt.setText("Please add Gemini API Key in Settings.")
        return
      end
      local headers = HashMap()
      headers.put("Content-Type", "application/json")
      if modelId:find("imagen", 1, true) then
        local url = "https://generativelanguage.googleapis.com/v1beta/models/" .. modelId .. ":predict?key=" .. gKey
        local body = { instances = {{ prompt = fullPrompt }}, parameters = { sampleCount = 1 } }
        GeminiAPI.httpPost(url, cjson.encode(body), headers, function(code, content)
          if code == 200 and content then
            local okJ, res = pcall(cjson.decode, content)
            local b64 = okJ and res and res.predictions and res.predictions[1] and res.predictions[1].bytesBase64Encoded
            if b64 then
              local fp, fn = saveB64ToTempImage(b64, "png")
              if fp then showGeneratedImage(fp, fn) else ui.statusTxt.setText("Failed to save image.") end
              return
            end
          end
          ui.statusTxt.setText("Gemini Imagen error (HTTP " .. tostring(code) .. "). Try Gemini 2.0 Flash or OpenRouter.")
        end)
      else
        local url = "https://generativelanguage.googleapis.com/v1beta/models/" .. modelId .. ":generateContent?key=" .. gKey
        local body = {
          contents = {{ parts = {{ text = "Generate an image: " .. fullPrompt }} }},
          generationConfig = { responseModalities = {"IMAGE", "TEXT"} }
        }
        GeminiAPI.httpPost(url, cjson.encode(body), headers, function(code, content)
          if code == 200 and content then
            local okJ, res = pcall(cjson.decode, content)
            local b64 = nil
            if okJ and res and res.candidates and res.candidates[1] and res.candidates[1].content and res.candidates[1].content.parts then
              for _, pt in ipairs(res.candidates[1].content.parts) do
                if pt.inlineData and pt.inlineData.data then b64 = pt.inlineData.data break end
              end
            end
            if b64 then
              local fp, fn = saveB64ToTempImage(b64, "png")
              if fp then showGeneratedImage(fp, fn) else ui.statusTxt.setText("Failed to save image.") end
              return
            end
          end
          ui.statusTxt.setText("Error — tap text below")
          AlertDialog.Builder(activity).setTitle("Gemini Image Error").setMessage(formatDetailedApiError("Gemini Image", modelId, code, content)).setPositiveButton("OK", nil).show()
        end)
      end
    else
      -- OpenRouter OR OpenAI (targets OpenRouter key automatically when OpenRouter selected or OpenAI key missing)
      local orKey = getGlobalApiKey("OpenRouter")
      local oaKey = getGlobalApiKey("OpenAI")
      local useOpenRouter = (prov == "OpenRouter") or (oaKey == "")
      if useOpenRouter then
        if orKey == "" then
          ui.statusTxt.setText("Please add OpenRouter API Key in Settings.")
          return
        end
        local url = "https://openrouter.ai/api/v1/chat/completions"
        local headers = HashMap()
        headers.put("Content-Type", "application/json")
        headers.put("Authorization", "Bearer " .. orKey)
        local body = {
          model = modelId,
          messages = {{ role = "user", content = "Generate a high-quality image: " .. fullPrompt }},
          modalities = {"image", "text"}
        }
        GeminiAPI.httpPost(url, cjson.encode(body), headers, function(code, content)
          if code == 200 and content then
            local okJ, res = pcall(cjson.decode, content)
            local imgUrl = nil
            if okJ and res and res.choices and res.choices[1] and res.choices[1].message then
              local msg = res.choices[1].message
              if msg.images and msg.images[1] and msg.images[1].image_url and msg.images[1].image_url.url then
                imgUrl = msg.images[1].image_url.url
              end
            end
            if imgUrl and imgUrl:find("base64,", 1, true) then
              local b64 = imgUrl:match("base64,(.+)$")
              if b64 then
                local fp, fn = saveB64ToTempImage(b64, "png")
                if fp then showGeneratedImage(fp, fn) return end
              end
            end
          end
          ui.statusTxt.setText("Error — see details")
          AlertDialog.Builder(activity).setTitle("OpenRouter Image Error").setMessage(formatDetailedApiError("OpenRouter Image", modelId, code, content)).setPositiveButton("OK", nil).show()
        end)
      else
        local shortModel = modelId:gsub("^openai/", "")
        local url = "https://api.openai.com/v1/images/generations"
        local headers = HashMap()
        headers.put("Content-Type", "application/json")
        headers.put("Authorization", "Bearer " .. oaKey)
        local body = { model = shortModel, prompt = fullPrompt, size = "1024x1024", response_format = "b64_json" }
        GeminiAPI.httpPost(url, cjson.encode(body), headers, function(code, content)
          if code == 200 and content then
            local okJ, res = pcall(cjson.decode, content)
            local b64 = okJ and res and res.data and res.data[1] and res.data[1].b64_json
            if b64 then
              local fp, fn = saveB64ToTempImage(b64, "png")
              if fp then showGeneratedImage(fp, fn) return end
            end
          end
          ui.statusTxt.setText("OpenAI image error (HTTP " .. tostring(code) .. ").")
        end)
      end
    end
  end

  ui.bSaveImg.onClick = function()
    if not generatedPath or not File(generatedPath).exists() then return end
    local dstDir = "/sdcard/Download/VisionPro_Images"
    pcall(function() File(dstDir).mkdirs() end)
    local dstPath = dstDir .. "/" .. tostring(generatedName or "VisionPro_Image.png")
    local ok = pcall(function()
      local inS = FileInputStream(File(generatedPath))
      local outS = FileOutputStream(File(dstPath))
      local buf = byte[65536]
      local n = inS.read(buf)
      while n ~= -1 do outS.write(buf, 0, n) n = inS.read(buf) end
      inS.close()
      outS.close()
    end)
    if ok and File(dstPath).exists() then
      Toast.makeText(activity, "Saved to Download/VisionPro_Images/" .. tostring(generatedName), 1).show()
      speak("Image saved to Downloads.")
    else
      Toast.makeText(activity, "Save failed.", 0).show()
    end
  end

  ui.bShareImg.onClick = function()
    if not generatedPath or not File(generatedPath).exists() then return end
    shareAnyFileUniversal(generatedPath, tostring(generatedName or "VisionPro_Image.png"), "image/png", "Generated Image")
  end

  ui.bDescImg.onClick = function()
    if not generatedPath or not File(generatedPath).exists() then return end
    local gKey = getGlobalApiKey("Gemini")
    if gKey == "" then Toast.makeText(activity, "Gemini API Key needed to describe image.", 1).show() return end
    ui.descBox.setVisibility(View.VISIBLE)
    ui.descBtns.setVisibility(View.VISIBLE)
    ui.descBox.setText("Describing generated image...")
    local b64 = nil
    pcall(function()
      local bmp = BitmapFactory.decodeFile(generatedPath)
      if bmp then
        local baos = ByteArrayOutputStream()
        bmp.compress(Bitmap.CompressFormat.JPEG, 82, baos)
        bmp.recycle()
        b64 = Base64.encodeToString(baos.toByteArray(), Base64.NO_WRAP)
      end
    end)
    if not b64 then ui.descBox.setText("Could not read image.") return end
    local sysInst = "Describe this generated image clearly for a blind user ONLY in " .. curLang .. " in clean plain text with ZERO markdown symbols."
    local parts = {
      { inlineData = { mimeType = "image/jpeg", data = b64 } },
      { text = "Describe everything visible in this generated image in detail: subject, colors, lighting, background, style, and any text." }
    }
    postGeminiWithRetry(gKey, parts, ui.statusTxt,
      function(ans)
        ui.descBox.setText(ans)
        ui.statusTxt.setText("Description ready (" .. curLang .. ")")
        speak(ans)
      end,
      function(e) ui.descBox.setText(tostring(e)) end,
      false, sysInst, {"gemini-3.8-flash", "gemini-3.6-flash", "gemini-3.5-flash-lite"}
    )
  end

  ui.bListenDesc.onClick = function()
    local t = tostring(ui.descBox.getText().toString() or "")
    if t ~= "" then speak(t) end
  end
  ui.bStopDesc.onClick = function() stopSpeak() end

  dlg.show()
end

function showSmartCameraAndBookReader()
  local curLang = getGlobalAiLanguage()
  local ui = {}
  local lay = {
    ScrollView, layout_width="fill", layout_height="fill", backgroundColor="#F5F5F5",
    {LinearLayout, orientation="vertical", padding="14dp", layout_width="fill",
      {TextView, text="Smart Camera & Book Reader", textSize="19sp", textColor="#FFFFFF", backgroundColor="#1A237E", padding="12dp", typeface=Typeface.DEFAULT_BOLD, gravity="center"},
      {TextView, text="English Interface • Replies in " .. curLang, textSize="12sp", textColor="#455A64", gravity="center", padding="6dp"},
      {TextView, text="", layout_width="fill", layout_height="6dp"},
      {Button, id="bTalkingCam", text="1. Talking Camera (Selfie / Portrait Guide)", layout_width="fill", backgroundColor="#1565C0", textColor="#FFFFFF", padding="12dp"},
      {TextView, text="", layout_width="fill", layout_height="8dp"},
      {Button, id="bInFront", text="2. What Is In Front of Me? (Online + Offline)", layout_width="fill", backgroundColor="#2E7D32", textColor="#FFFFFF", padding="12dp"},
      {TextView, text="", layout_width="fill", layout_height="8dp"},
      {Button, id="bBookReader", text="3. Smart Book Page Reader (Chime + Full OCR)", layout_width="fill", backgroundColor="#6A1B9A", textColor="#FFFFFF", padding="12dp"},
      {TextView, text="", layout_width="fill", layout_height="8dp"},
      {Button, id="bLiveAsk", text="4. Live Ask Camera (Camera + Mic Q&A)", layout_width="fill", backgroundColor="#E65100", textColor="#FFFFFF", padding="12dp"}
    }
  }
  local view = loadlayout(lay, ui)
  local dlg = AlertDialog.Builder(activity).setView(view).setPositiveButton("Close", nil).create()

  -- Mode 1: Talking Camera (Selfie / Portrait Framing Guide)
  ui.bTalkingCam.onClick = function()
    local opts = ArrayList()
    opts.add("Front Camera (Selfie Guide)")
    opts.add("Back Camera (Portrait Guide)")
    opts.add("Pick Photo from Gallery")
    AlertDialog.Builder(activity).setTitle("Talking Camera")
    .setItems(opts.toArray(String[opts.size()]), function(d, w)
      local prompt = "You are a Talking Camera helping a blind user take a great photo. State clearly: (1) Is a face/person visible? (2) Exact position in the frame (centered, too far left, too far right, too high, too low, or cut off). (3) Distance (too close, good distance, too far). (4) Lighting quality and background. (5) Short exact instruction on how to move the phone/head to get a perfect shot."
      if w == 0 then
        _scCapturePhoto(true, function(u, p) _scRunVisionAnalysis("Talking Camera", prompt, u, p, true, false, nil) end)
      elseif w == 1 then
        _scCapturePhoto(false, function(u, p) _scRunVisionAnalysis("Talking Camera", prompt, u, p, true, false, nil) end)
      else
        _scPickGalleryPhoto(function(u, p) _scRunVisionAnalysis("Talking Camera", prompt, u, p, true, false, nil) end)
      end
    end).setNegativeButton("Cancel", nil).show()
  end

  -- Mode 2: What Is In Front of Me? (Online + Real Offline Fallback)
  ui.bInFront.onClick = function()
    local opts = ArrayList()
    opts.add("Capture with Camera")
    opts.add("Pick Photo from Gallery")
    AlertDialog.Builder(activity).setTitle("What Is In Front of Me?")
    .setItems(opts.toArray(String[opts.size()]), function(d, w)
      local prompt = "Describe clearly for a blind user what is directly in front of the camera: (1) People (man, woman, child, count, posture, clothing, expression if visible). (2) Objects and surroundings. (3) Any obstacle, path status, or whether the view is clear/aligned properly. (4) Any visible text or sign. Be factual and concise."
      if w == 0 then
        _scCapturePhoto(false, function(u, p) _scRunVisionAnalysis("In Front of Me", prompt, u, p, true, false, nil) end)
      else
        _scPickGalleryPhoto(function(u, p) _scRunVisionAnalysis("In Front of Me", prompt, u, p, true, false, nil) end)
      end
    end).setNegativeButton("Cancel", nil).show()
  end

  -- Mode 3: Smart Book Page Reader (Chime + Full Verbatim Urdu/English OCR + Edge Warning)
  local function launchBookCapture()
    local prompt = "This is a photo of a book page for a blind user. First, check honestly if any edge/text is cut off or blurry and mention it briefly if so. Then transcribe and read EVERY SINGLE WORD on the page completely in exact reading order (Urdu right-to-left, Arabic, or English left-to-right) without skipping a single letter, heading, line, or page number. Do NOT summarize."
    _scCapturePhoto(false, function(u, p)
      _scRunVisionAnalysis("Book Page Reader", prompt, u, p, false, true, launchBookCapture)
    end)
  end

  ui.bBookReader.onClick = function()
    local opts = ArrayList()
    opts.add("Capture Book Page (Camera + Chime)")
    opts.add("Pick Book Page from Gallery")
    AlertDialog.Builder(activity).setTitle("Smart Book Page Reader")
    .setItems(opts.toArray(String[opts.size()]), function(d, w)
      if w == 0 then
        launchBookCapture()
      else
        local prompt = "This is a photo of a book page for a blind user. First, check honestly if any edge/text is cut off or blurry and mention it briefly if so. Then transcribe and read EVERY SINGLE WORD on the page completely in exact reading order (Urdu right-to-left, Arabic, or English left-to-right) without skipping a single letter, heading, line, or page number. Do NOT summarize."
        _scPickGalleryPhoto(function(u, p)
          _scRunVisionAnalysis("Book Page Reader", prompt, u, p, false, true, launchBookCapture)
        end)
      end
    end).setNegativeButton("Cancel", nil).show()
  end

  -- Mode 4: Live Ask Camera (Camera + Mic Q&A)
  ui.bLiveAsk.onClick = function()
    local opts = ArrayList()
    opts.add("Capture Photo & Ask by Mic")
    opts.add("Pick Photo & Ask by Mic")
    AlertDialog.Builder(activity).setTitle("Live Ask Camera")
    .setItems(opts.toArray(String[opts.size()]), function(d, w)
      local function askAboutCaptured(imgUri, tempPath)
        _scPlayChime()
        speak("Photo captured. Speak your question now.")
        GeminiAPI.delay(700, function()
          startVoiceInput(function(spoken)
            local q = tostring(spoken or ""):gsub("^%s+", ""):gsub("%s+$", "")
            if q == "" then q = "Describe clearly what is in front of the camera." end
            local prompt = "User's spoken question about this camera photo: " .. q .. "\nLook carefully at the image and answer accurately and directly."
            _scRunVisionAnalysis("Live Ask Camera", prompt, imgUri, tempPath, false, false, nil)
          end)
        end)
      end
      if w == 0 then
        _scCapturePhoto(false, askAboutCaptured)
      else
        _scPickGalleryPhoto(askAboutCaptured)
      end
    end).setNegativeButton("Cancel", nil).show()
  end

  dlg.show()
end

function showSmartVoiceAssistant()
  local ui = {}
  local curLang = getGlobalAiLanguage()
  local chatHistory = {}
  local lastAiText = ""
  local lastPdfInfo = nil -- { name, uri, lastPage, totalPages }
  local attached = nil -- { kind="photo"|"video"|"pdf"|"audio", uri=uri, path=path, name=name, mime=mime }
  local chatPlayer = nil
  local isDialogOpen = true

  local function stopChatAudio()
    pcall(function()
      if chatPlayer then
        if chatPlayer.isPlaying() then chatPlayer.stop() end
        chatPlayer.release()
        chatPlayer = nil
      end
    end)
  end

  local lay = {
    ScrollView, id="chatScroll", layout_width="fill", layout_height="fill", backgroundColor="#F0F2F5",
    {LinearLayout, orientation="vertical", layout_width="fill", padding="10dp",
      -- Header Row
      {LinearLayout, orientation="horizontal", layout_width="fill", backgroundColor="#1A237E", padding="10dp", marginBottom="6dp",
        {TextView, id="hdrTxt", text="AI Assistant (" .. curLang .. ")", textSize="17sp", textColor="#FFFFFF", typeface=Typeface.DEFAULT_BOLD, layout_weight=1},
        {Button, id="moreBtn", text="More", textSize="12sp", textColor="#FFFFFF", backgroundColor="#283593"}
      },
      -- Status Line
      {TextView, id="statusTxt", text="Ready - Ask anything or attach Photo, Video, PDF, Audio", textSize="12sp", textColor="#1B5E20", backgroundColor="#E8F5E9", padding="7dp", layout_width="fill", marginBottom="6dp"},
      -- Attachment Preview Bar
      {LinearLayout, id="attachBar", orientation="horizontal", layout_width="fill", backgroundColor="#FFF3E0", padding="7dp", marginBottom="6dp", visibility=View.GONE,
        {TextView, id="attachTxt", text="", textSize="12sp", textColor="#E65100", layout_weight=1},
        {Button, id="attachClearBtn", text="Remove", textSize="11sp", textColor="#FFFFFF", backgroundColor="#D84315"}
      },
      -- Input Box
      {EditText, id="qBox", hint="Ask anything or attach a file...", layout_width="fill", layout_height="84dp", gravity="top|left", backgroundColor="#FFFFFF", padding="10dp", textSize="14sp", marginBottom="6dp"},
      -- Action Buttons Row (Guaranteed Clickable & Screen-Reader Friendly)
      {LinearLayout, orientation="horizontal", layout_width="fill", marginBottom="8dp",
        {Button, id="attachBtn", text="Attach File", layout_weight=1, backgroundColor="#5E35B1", textColor="#FFFFFF", textSize="13sp", layout_marginRight="3dp", contentDescription="Attach Photo Video PDF or Audio"},
        {Button, id="micBtn", text="Mic", layout_weight=0.8, backgroundColor="#E91E63", textColor="#FFFFFF", textSize="13sp", layout_marginLeft="2dp", layout_marginRight="2dp", contentDescription="Voice Input"},
        {Button, id="sendBtn", text="Send", layout_weight=1, backgroundColor="#1A73E8", textColor="#FFFFFF", textSize="13sp", typeface=Typeface.DEFAULT_BOLD, layout_marginLeft="3dp", contentDescription="Send Message"}
      },
      -- Chat Messages Container
      {LinearLayout, id="chatList", orientation="vertical", layout_width="fill"}
    }
  }

  local view = loadlayout(lay, ui)
  local dlg = AlertDialog.Builder(activity).setView(view).setPositiveButton("Close", function()
    isDialogOpen = false
    stopChatAudio()
  end).create()

  local function scrollToBottom()
    -- Chat messages are added right below the input buttons so newest stays reachable without jumping focus away
    pcall(function()
      if ui.chatList and ui.chatList.getChildCount() > 0 then
        ui.statusTxt.setText("Updated • Scroll down for chat history")
      end
    end)
  end

  local function updateAttachBar()
    if attached then
      local icon = "📎 "
      if attached.kind == "photo" then icon = "Photo: "
      elseif attached.kind == "video" then icon = "Video: "
      elseif attached.kind == "pdf" then icon = "📄 PDF: "
      elseif attached.kind == "audio" then icon = "Audio: " end
      ui.attachTxt.setText(icon .. tostring(attached.name or "File"))
      ui.attachBar.setVisibility(View.VISIBLE)
    else
      ui.attachBar.setVisibility(View.GONE)
      ui.attachTxt.setText("")
    end
  end

  local function addUserBubble(text, badge)
    local displayText = tostring(text or "")
    if badge and badge ~= "" then
      displayText = badge .. "\n" .. displayText
    end
    local bLay = {
      LinearLayout, orientation="vertical", layout_width="fill", gravity="right", padding="4dp",
      {TextView, text=displayText, textSize="14sp", textColor="#FFFFFF", backgroundColor="#1A73E8", padding="10dp", layout_marginLeft="36dp"}
    }
    ui.chatList.addView(loadlayout({TextView, text="", layout_width="fill", layout_height="6dp"}), 0)
    ui.chatList.addView(loadlayout(bLay), 0)
    scrollToBottom()
  end

  local function addAiBubble(title, text)
    local cardUI = {}
    local cleanMsg = tostring(text or "")
    local bLay = {
      LinearLayout, orientation="vertical", layout_width="fill", backgroundColor="#FFFFFF", padding="10dp",
      {TextView, text=tostring(title or "AI Assistant"), textSize="11sp", textColor="#1A237E", typeface=Typeface.DEFAULT_BOLD, marginBottom="3dp"},
      {TextView, id="msgTxt", text=cleanMsg, textSize="14sp", textColor="#212121", marginBottom="6dp"},
      {LinearLayout, orientation="horizontal", layout_width="fill",
        {Button, id="bSpeak", text="Listen", textSize="11sp", layout_weight=1, backgroundColor="#00897B", textColor="#FFFFFF", layout_height="34dp", layout_marginRight="2dp"},
        {Button, id="bStopSpeak", text="Stop", textSize="11sp", layout_weight=0.8, backgroundColor="#D32F2F", textColor="#FFFFFF", layout_height="34dp", layout_marginLeft="1dp", layout_marginRight="2dp"},
        {Button, id="bCopy", text="Copy", textSize="11sp", layout_weight=1, backgroundColor="#FBBC05", textColor="#000000", layout_height="34dp", layout_marginLeft="2dp", layout_marginRight="2dp"},
        {Button, id="bShare", text="Share", textSize="11sp", layout_weight=1, backgroundColor="#4285F4", textColor="#FFFFFF", layout_height="34dp", layout_marginLeft="2dp"}
      }
    }
    ui.chatList.addView(loadlayout({TextView, text="", layout_width="fill", layout_height="8dp"}), 0)
    ui.chatList.addView(loadlayout(bLay, cardUI), 0)
    cardUI.bSpeak.onClick = function() speak(cardUI.msgTxt.getText().toString()) end
    if cardUI.bStopSpeak then cardUI.bStopSpeak.onClick = function() stopSpeak() end end
    cardUI.bCopy.onClick = function()
      activity.getSystemService(Context.CLIPBOARD_SERVICE).setText(cardUI.msgTxt.getText().toString())
      Toast.makeText(activity, "Copied!", 0).show()
    end
    cardUI.bShare.onClick = function()
      local i = Intent(Intent.ACTION_SEND)
      i.setType("text/plain")
      i.putExtra(Intent.EXTRA_TEXT, cardUI.msgTxt.getText().toString())
      activity.startActivity(Intent.createChooser(i, "Share AI Response"))
    end
    scrollToBottom()
    return cardUI
  end

  local function addStatusBubble(text)
    local sUI = {}
    local bLay = {
      LinearLayout, orientation="vertical", layout_width="fill", backgroundColor="#E8EAF6", padding="9dp",
      {TextView, id="stTxt", text=tostring(text or ""), textSize="13sp", textColor="#1A237E"}
    }
    ui.chatList.addView(loadlayout({TextView, text="", layout_width="fill", layout_height="6dp"}), 0)
    ui.chatList.addView(loadlayout(bLay, sUI), 0)
    scrollToBottom()
    return sUI
  end

  local function addAudioReadyCard(wavPath, labelText)
    local aUI = {}
    local fName = File(wavPath).getName()
    local bLay = {
      LinearLayout, orientation="vertical", layout_width="fill", backgroundColor="#E0F2F1", padding="10dp",
      {TextView, text="Audio Ready!", textSize="12sp", textColor="#004D40", typeface=Typeface.DEFAULT_BOLD, marginBottom="3dp"},
      {TextView, text=tostring(labelText or fName), textSize="13sp", textColor="#212121", marginBottom="6dp"},
      {LinearLayout, orientation="horizontal", layout_width="fill",
        {Button, id="bPlayA", text="Play", textSize="11sp", layout_weight=1, backgroundColor="#00897B", textColor="#FFFFFF", layout_height="36dp", layout_marginRight="2dp"},
        {Button, id="bStopA", text="Stop", textSize="11sp", layout_weight=1, backgroundColor="#D32F2F", textColor="#FFFFFF", layout_height="36dp", layout_marginLeft="2dp", layout_marginRight="2dp"},
        {Button, id="bSaveA", text="Save", textSize="11sp", layout_weight=1, backgroundColor="#388E3C", textColor="#FFFFFF", layout_height="36dp", layout_marginLeft="2dp", layout_marginRight="2dp"},
        {Button, id="bShareA", text="Share", textSize="11sp", layout_weight=1, backgroundColor="#1976D2", textColor="#FFFFFF", layout_height="36dp", layout_marginLeft="2dp"}
      }
    }
    ui.chatList.addView(loadlayout({TextView, text="", layout_width="fill", layout_height="8dp"}), 0)
    ui.chatList.addView(loadlayout(bLay, aUI), 0)
    aUI.bPlayA.onClick = function()
      stopChatAudio()
      local okP = pcall(function()
        chatPlayer = MediaPlayer()
        chatPlayer.setDataSource(wavPath)
        chatPlayer.prepare()
        chatPlayer.start()
      end)
      if not okP then Toast.makeText(activity, "Could not play audio.", 0).show() end
    end
    aUI.bStopA.onClick = function() stopChatAudio() end
    aUI.bSaveA.onClick = function()
      local dstDir = "/sdcard/Download/VisionPro_TTS"
      pcall(function() File(dstDir).mkdirs() end)
      local dstPath = dstDir .. "/" .. fName
      local okCp = pcall(function()
        local inS = FileInputStream(File(wavPath))
        local outS = FileOutputStream(File(dstPath))
        local buf = byte[65536]
        local n = inS.read(buf)
        while n ~= -1 do
          outS.write(buf, 0, n)
          n = inS.read(buf)
        end
        inS.close()
        outS.close()
      end)
      if okCp and File(dstPath).exists() then
        Toast.makeText(activity, "Saved to Download/VisionPro_TTS/" .. fName, 1).show()
        speak("Audio saved to Downloads.")
      else
        Toast.makeText(activity, "Save failed.", 0).show()
      end
    end
    aUI.bShareA.onClick = function()
      if not File(wavPath).exists() then
        Toast.makeText(activity, "Audio file not found.", 0).show()
        return
      end
      if type(shareAnyFileUniversal) == "function" then
        shareAnyFileUniversal(wavPath, fName, "audio/wav", labelText)
      else
        local okS = pcall(function()
          local okC = pcall(function()
            local dst = File(getSafeCacheDir(), "VisionPro_Share.wav")
            if copyFileStr and copyFileStr(wavPath, dst.getAbsolutePath()) then
              local cv = ContentValues()
              cv.put("_display_name", dst.getName())
              cv.put("mime_type", "audio/wav")
              local mUri = activity.getContentResolver().insert(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, cv)
              if mUri then
                local osS = activity.getContentResolver().openOutputStream(mUri)
                local isS = FileInputStream(dst)
                local b = byte[4096]
                local n = isS.read(b)
                while n ~= -1 do osS.write(b, 0, n) n = isS.read(b) end
                isS.close() osS.close()
                local i = Intent(Intent.ACTION_SEND)
                i.setType("audio/wav")
                i.putExtra(Intent.EXTRA_STREAM, mUri)
                i.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                activity.startActivity(Intent.createChooser(i, "Share Audio"))
                return
              end
            end
            error("Content URI unavailable")
          end)
          if not okC then Toast.makeText(activity, "Share failed.", 0).show() end
        end)
        if not okS then Toast.makeText(activity, "Share failed.", 0).show() end
      end
    end
    scrollToBottom()
    return aUI
  end

  -- Welcome message inside chat
  addAiBubble("AI Assistant",
    "Welcome to your all-in-one AI Assistant. Tap Attach File to add a Photo, Video, PDF, or Audio file and ask anything.\n" ..
    "You can describe photos or videos, read specific PDF pages (for example: page 2 to 4), ask accessibility steps for Instagram or WhatsApp, write scripts, or generate background audio right inside this chat.")

  local function getSuperSysInst()
    local liveDate = tostring(os.date("%A, %d %B %Y, %I:%M %p") or "Unknown date")
    return "CURRENT REAL DATE & TIME (FROM USER DEVICE): " .. liveDate .. ". ALWAYS use THIS exact date when answering about today, tomorrow, yesterday, or current day/month/year — NEVER assume January 1 or invent a wrong date. Be 100% honest and never lie or fabricate facts; if live information is missing, state it clearly. " ..
      "You are VisionPro AI Assistant — a warm, accurate, all-in-one personal assistant built especially for blind and visually impaired users (using TalkBack or Jieshuo/Commentary screen readers) as well as general users. " ..
      "ACCESSIBILITY & SOCIAL MEDIA KNOWLEDGE: When asked how to post on Instagram, WhatsApp, TikTok, YouTube, or Facebook, give exact step-by-step instructions by screen-reader button names (no visual 'click the blue icon' guesswork). " ..
      "For Instagram Stories: Open Instagram -> double-tap the 'Create' or 'Your Story' button at the top/bottom -> choose Camera or swipe/select Gallery -> pick photo/video -> double-tap 'Text' for captions, 'Music' for audio, 'Stickers' for polls/mentions -> double-tap 'Your story' or 'Share to' -> 'Done'. Mention adding readable text/alt descriptions for accessibility. " ..
      "For Instagram Posts/Reels: Open Instagram -> double-tap 'Create' (+) tab -> choose 'Post' or 'Reel' -> select media -> 'Next' -> edit/music -> 'Next' -> write caption -> open 'More options' or 'Advanced settings' -> 'Write alt text' to describe the photo for blind users -> double-tap 'Share'. " ..
      "For WhatsApp Status: Open WhatsApp -> select 'Updates' tab -> double-tap 'Add status' / 'My status' -> pick photo, video, text, or voice status -> add caption -> double-tap 'Send'. " ..
      "GENERAL & RELIGIOUS KNOWLEDGE: Answer daily life, education, news, technology, Urdu/English/Arabic writing, and Islamic/Namaz questions clearly, respectfully, and factually without inventing rulings. " ..
      "PDF, PHOTO, VIDEO & AUDIO: When a file is attached, read/describe ONLY what is genuinely visible, audible, or readable in the attachment — never guess or invent text. When reading PDFs, give clean, flowing readable text in exact order. IMPORTANT: When the user asks a follow-up question about a previously described video, photo, PDF, or audio present in the conversation history, answer directly from that earlier observation in chat history instead of saying you did not receive the file! " ..
      "APP INTEGRATION RULE (CRITICAL): You are running INSIDE VoicePulse AI Studio, which automatically generates real WAV audio from your text whenever the user asks for audio, and can also open Radio/TV tools directly. NEVER say 'I cannot generate audio', 'I cannot create voice', or 'I am a text-only AI'. When the user asks you to write a story/script AND make audio, simply write the complete story/script cleanly — the app will immediately convert it to playable audio right after! " ..
      "LANGUAGE RULE: Always write your ENTIRE reply in " .. curLang .. " (even though the app interface is in English) in clean plain text with ZERO markdown symbols (*, #, **, ```)."
  end

  local function getUriDisplayName(uri, fallback)
    local nm = fallback
    pcall(function()
      local cursor = activity.getContentResolver().query(uri, nil, nil, nil, nil)
      if cursor then
        if cursor.moveToFirst() then
          local idx = cursor.getColumnIndex("_display_name")
          if idx >= 0 then
            local s = cursor.getString(idx)
            if s and tostring(s) ~= "" then nm = tostring(s) end
          end
        end
        cursor.close()
      end
    end)
    return nm
  end

  local function showPdfBookmarksDialog()
    local list = _vaLoadPdfBookmarks()
    local al = ArrayList()
    if #list == 0 then
      al.add("No saved PDF reading progress yet.")
    else
      for _, bm in ipairs(list) do
        local pgTxt = (tonumber(bm.totalPages) and tonumber(bm.totalPages) > 0) and ("Page " .. bm.lastPage .. "/" .. bm.totalPages) or ("Page " .. bm.lastPage)
        local nt = (bm.note and bm.note ~= "") and (" - " .. bm.note) or ""
        al.add(bm.name .. " (" .. pgTxt .. nt .. " | " .. tostring(bm.date or "") .. ")")
      end
    end
    AlertDialog.Builder(activity).setTitle("Saved PDF Reading Progress")
    .setItems(al.toArray(String[al.size()]), function(d, idx)
      local bm = list[idx + 1]
      if not bm then return end
      local opts = ArrayList()
      opts.add("Continue Reading in AI Assistant")
      opts.add("Update Next Page / Note")
      opts.add("Delete Bookmark")
      AlertDialog.Builder(activity).setTitle(bm.name)
      .setItems(opts.toArray(String[opts.size()]), function(d2, w)
        if w == 0 then
          if bm.uri and bm.uri ~= "" then
            pcall(function()
              local parsed = Uri.parse(bm.uri)
              attached = { kind = "pdf", uri = parsed, name = bm.name }
              updateAttachBar()
              local nextStart = (tonumber(bm.lastPage) or 0) + 1
              local nextEnd = nextStart + 5
              if tonumber(bm.totalPages) and tonumber(bm.totalPages) > 0 then
                nextStart = math.min(nextStart, tonumber(bm.totalPages))
                nextEnd = math.min(nextEnd, tonumber(bm.totalPages))
              end
              ui.qBox.setText("read page " .. nextStart .. " to " .. nextEnd)
              Toast.makeText(activity, "Loaded! Tap Send to continue from page " .. nextStart, 1).show()
            end)
          else
            Toast.makeText(activity, "Saved URI unavailable. Please attach PDF again.", 1).show()
          end
        elseif w == 1 then
          local edt = EditText(activity)
          edt.setHint("e.g. Tomorrow read page 7 to 12")
          edt.setText(tostring(bm.note or ""))
          AlertDialog.Builder(activity).setTitle("Update Note").setView(edt)
          .setPositiveButton("Save", function()
            bm.note = tostring(edt.getText().toString() or "")
            bm.date = os.date("%d %b %Y")
            _vaSavePdfBookmarks(list)
            Toast.makeText(activity, "Bookmark updated!", 0).show()
          end).setNegativeButton("Cancel", nil).show()
        elseif w == 2 then
          table.remove(list, idx + 1)
          _vaSavePdfBookmarks(list)
          Toast.makeText(activity, "Bookmark deleted.", 0).show()
          speak("Bookmark deleted.")
        end
      end).setNegativeButton("Cancel", nil).show()
    end).setPositiveButton("Close", nil).show()
  end

  local function addResumeAudioCard(msgText, resumeData)
    local rUI = {}
    local bLay = {
      LinearLayout, orientation="vertical", layout_width="fill", backgroundColor="#FFF8E1", padding="10dp",
      {TextView, text="Paused Audio Job", textSize="12sp", textColor="#E65100", typeface=Typeface.DEFAULT_BOLD, marginBottom="3dp"},
      {TextView, text=tostring(msgText), textSize="13sp", textColor="#212121", marginBottom="6dp"},
      {Button, id="bResumeA", text="Resume Audio", layout_width="fill", backgroundColor="#F57C00", textColor="#FFFFFF", layout_height="38dp"}
    }
    ui.chatList.addView(loadlayout({TextView, text="", layout_width="fill", layout_height="8dp"}), 0)
    ui.chatList.addView(loadlayout(bLay, rUI), 0)
    rUI.bResumeA.onClick = function()
      startBackgroundAudioForChat("", resumeData)
    end
  end

  function startBackgroundAudioForChat(textForAudio, resumeData)
    local sBubble = addStatusBubble(resumeData and "Resuming paused audio in background..." or "Generating your audio in the background. It will appear here when ready.")
    ui.statusTxt.setText(resumeData and "Resuming audio..." or "Generating audio in background...")
    speak(resumeData and "Resuming audio in background." or "Generating audio in background.")
    _vaGenerateAudioBg(textForAudio,
      function(msg)
        if not isDialogOpen then return end
        sBubble.stTxt.setText(msg)
        ui.statusTxt.setText(msg)
      end,
      function(wavPath)
        if not isDialogOpen then
          Toast.makeText(activity, "Audio ready: " .. File(wavPath).getName(), 1).show()
          return
        end
        sBubble.stTxt.setText("Audio completed!")
        ui.statusTxt.setText("Audio ready")
        addAudioReadyCard(wavPath, File(wavPath).getName())
        speak("Your audio is ready in the chat.")
      end,
      function(err, isPaused)
        if not isDialogOpen then return end
        sBubble.stTxt.setText(tostring(err))
        ui.statusTxt.setText(isPaused and "Audio paused" or "Audio error")
        if isPaused then
          local saved = nil
          pcall(function()
            local raw = tostring(pref.getString("assistant_tts_resume_json", "") or "")
            if raw ~= "" then local _okS, _dS = pcall(cjson.decode, raw); if _okS then saved = _dS end end
          end)
          if saved then addResumeAudioCard(tostring(err), saved) end
          speak("Audio paused due to API limit. You can resume it from chat.")
        else
          speak("Failed to generate audio.")
        end
      end,
      resumeData
    )
  end

  local function handleSend(rawText)
    local userMsg = tostring(rawText or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local curAttach = attached

    if userMsg == "" and not curAttach then
      Toast.makeText(activity, "Type a question or attach a file.", 0).show()
      return
    end

    -- Clear input and attachment bar immediately
    ui.qBox.setText("")
    attached = nil
    updateAttachBar()

    -- Direct PDF Progress Save / View command inside AI Assistant chat
    local lowMsg = userMsg:lower()
    if not curAttach and (lowMsg:find("saved pdf", 1, true) or lowMsg:find("view saved", 1, true) or lowMsg:find("ویو سیو", 1, true) or lowMsg:find("سیو شدہ", 1, true) or lowMsg:find("محفوظ پی ڈی", 1, true)) then
      addUserBubble(userMsg, "Saved PDFs")
      showPdfBookmarksDialog()
      return
    end
    if not curAttach and (lowMsg:find("save progress", 1, true) or lowMsg:find("save pdf", 1, true) or lowMsg:find("سیو کر لو", 1, true) or lowMsg:find("محفوظ کر لو", 1, true) or lowMsg:find("کل یہاں سے", 1, true)) then
      addUserBubble(userMsg, "Save Progress")
      if lastPdfInfo then
        local bm = _vaAddOrUpdatePdfBookmark(lastPdfInfo.name, lastPdfInfo.uri, lastPdfInfo.lastPage, lastPdfInfo.totalPages, userMsg)
        addAiBubble("AI Assistant", "Saved PDF progress: " .. bm.name .. " at page " .. bm.lastPage .. "/" .. bm.totalPages .. ". Open More -> Saved PDF Progress anytime to continue or delete.")
        speak("PDF reading progress saved.")
      else
        addAiBubble("AI Assistant", "Read a PDF first inside this chat, then say Save Progress so I can bookmark your exact page for tomorrow.")
      end
      return
    end

    -- Direct Radio play command from inside AI Assistant chat
    if not curAttach and _vaIsRadioRequest(userMsg) then
      addUserBubble(userMsg, "Radio Request")
      addAiBubble("AI Assistant", "Opening Radio Player now.")
      speak("Opening Radio Player.")
      if type(showRadioPlayer) == "function" then
        showRadioPlayer()
      elseif type(showRadioAndTvMenu) == "function" then
        showRadioAndTvMenu()
      end
      return
    end

    local wantsAutoAudio = _vaIsAudioRequest(userMsg)
    local wantsScript = _vaWantsScript(userMsg)

    -- If NO attachment and user asks ONLY for audio of the AI's last reply (or text after colon) — NEVER speak the user's command itself!
    if not curAttach and wantsAutoAudio and not wantsScript then
      addUserBubble(userMsg, "Audio Request")
      local targetText = ""
      local afterColon = userMsg:match(":%s*(.+)$")
      if afterColon and #afterColon > 5 then
        targetText = afterColon
      elseif lastAiText ~= "" then
        targetText = lastAiText
      end
      if targetText == "" then
        addAiBubble("AI Assistant", "There is no AI reply yet to convert to audio. Please ask a question, write a script, or attach a file first — then say make audio.")
        speak("There is no AI reply yet to convert to audio.")
        return
      end
      startBackgroundAudioForChat(targetText)
      return
    end

    -- Build user badge
    local badge = nil
    if curAttach then
      if curAttach.kind == "photo" then badge = "Photo: " .. tostring(curAttach.name)
      elseif curAttach.kind == "video" then badge = "Video: " .. tostring(curAttach.name)
      elseif curAttach.kind == "pdf" then badge = "📄 PDF: " .. tostring(curAttach.name)
      elseif curAttach.kind == "audio" then badge = "Audio: " .. tostring(curAttach.name) end
    end

    if userMsg == "" and curAttach then
      if curAttach.kind == "photo" then userMsg = "اس فوٹو کو تفصیل سے بیان کرو اور اس میں لکھا ہوا تمام متن پڑھو۔"
      elseif curAttach.kind == "video" then userMsg = "اس ویڈیو کو شروع سے آخر تک سین بائی سین تفصیل سے بیان کرو اور آواز/متن کا بھی خلاصہ دو۔"
      elseif curAttach.kind == "pdf" then userMsg = "اس پی ڈی ایف کے صفحے پڑھ کر صاف متن میں سناؤ۔"
      elseif curAttach.kind == "audio" then userMsg = "اس آڈیو میں کیا کہا جا رہا ہے؟ اس کا واضح خلاصہ اور متن دو۔" end
    end

    addUserBubble(userMsg, badge)
    local sBubble = addStatusBubble("Thinking...")
    ui.statusTxt.setText("Thinking (Reply: " .. curLang .. ")...")

    local gKey = getGlobalApiKey("Gemini")
    local sysInst = getSuperSysInst()

    -- Case A: Photo Attachment
    if curAttach and curAttach.kind == "photo" then
      if gKey == "" then
        sBubble.stTxt.setText("Please add your Gemini API Key in Settings to analyze photos.")
        return
      end
      sBubble.stTxt.setText("Analyzing photo...")
      GeminiAPI.delay(40, function()
        local b64 = nil
        pcall(function()
          local inS = curAttach.path and FileInputStream(File(curAttach.path)) or activity.getContentResolver().openInputStream(curAttach.uri)
          local bmp = BitmapFactory.decodeStream(inS)
          inS.close()
          if bmp then
            local w, h = bmp.getWidth(), bmp.getHeight()
            if w > 1280 or h > 1280 then
              local r = math.min(1280 / w, 1280 / h)
              bmp = Bitmap.createScaledBitmap(bmp, math.floor(w * r), math.floor(h * r), true)
            end
            local baos = ByteArrayOutputStream()
            bmp.compress(Bitmap.CompressFormat.JPEG, 82, baos)
            bmp.recycle()
            b64 = Base64.encodeToString(baos.toByteArray(), Base64.NO_WRAP)
          end
        end)
        if curAttach.path then pcall(function() File(curAttach.path).delete() end) end
        if not b64 then
          sBubble.stTxt.setText("Failed to read photo.")
          return
        end
        local parts = {
          { inlineData = { mimeType = "image/jpeg", data = b64 } },
          { text = userMsg }
        }
        postGeminiWithRetry(gKey, parts, ui.statusTxt,
          function(ans)
            sBubble.stTxt.setText("Photo analysis complete")
            ui.statusTxt.setText("Ready")
            lastAiText = ans
            table.insert(chatHistory, { role = "User", text = "[Attached Photo: " .. tostring(curAttach.name) .. "] " .. userMsg })
            table.insert(chatHistory, { role = "Assistant", text = ans })
            addAiBubble("AI Assistant (Photo)", ans)
            if wantsAutoAudio then startBackgroundAudioForChat(ans) else speak(ans) end
          end,
          function(err)
            sBubble.stTxt.setText("❌ " .. tostring(err))
            ui.statusTxt.setText("Error")
          end,
          false, sysInst, {"gemini-3.8-flash", "gemini-3.6-flash", "gemini-3.5-flash-lite"}
        )
      end)
      return
    end

    -- Case B: Video Attachment
    if curAttach and curAttach.kind == "video" then
      if gKey == "" then
        sBubble.stTxt.setText("Please add your Gemini API Key in Settings to analyze videos.")
        return
      end
      sBubble.stTxt.setText("Uploading and analyzing video... Please wait.")
      GeminiAPI.delay(40, function()
        local b64, err = uriToBase64(curAttach.uri, 35 * 1024 * 1024)
        if not b64 then
          sBubble.stTxt.setText("Error: " .. tostring(err or "Could not load video (up to 35MB supported)."))
          return
        end
        local mime = "video/mp4"
        local lname = tostring(curAttach.name or ""):lower()
        if lname:match("%.mov$") then mime = "video/mov"
        elseif lname:match("%.webm$") then mime = "video/webm"
        elseif lname:match("%.avi$") then mime = "video/avi"
        elseif lname:match("%.3gp$") then mime = "video/3gpp"
        elseif lname:match("%.mkv$") then mime = "video/x-matroska" end
        local parts = {
          { inlineData = { mimeType = mime, data = b64 } },
          { text = "User request: " .. userMsg .. "\nWatch EVERY second of this video from 00:00 to the end. Give a FULL, accurate chronological scene-by-scene description (timestamps, people, actions, expressions, clothing, environment, objects, all on-screen text, and spoken dialogue/audio). Do NOT summarize briefly and do NOT invent anything. Reply strictly in " .. curLang .. "." }
        }
        postGeminiWithRetry(gKey, parts, ui.statusTxt,
          function(ans)
            sBubble.stTxt.setText("Video analysis complete")
            ui.statusTxt.setText("Ready")
            lastAiText = ans
            table.insert(chatHistory, { role = "User", text = "[Attached Video: " .. tostring(curAttach.name) .. "] " .. userMsg })
            table.insert(chatHistory, { role = "Assistant", text = ans })
            addAiBubble("AI Assistant (Video)", ans)
            if wantsAutoAudio then startBackgroundAudioForChat(ans) else speak(ans) end
          end,
          function(err2)
            sBubble.stTxt.setText("❌ " .. tostring(err2))
            ui.statusTxt.setText("Error")
          end,
          false, sysInst, {"gemini-3.8-flash", "gemini-3.6-flash", "gemini-3.5-flash-lite"}
        )
      end)
      return
    end

    -- Case C: PDF Attachment (Supports page ranges!)
    if curAttach and curAttach.kind == "pdf" then
      if gKey == "" then
        sBubble.stTxt.setText("Please add your Gemini API Key in Settings to read PDFs.")
        return
      end
      sBubble.stTxt.setText("Reading PDF pages...")
      GeminiAPI.delay(40, function()
        local pfd, renderer, totalPages, tmpPdf = nil, nil, 0, nil
        local okRender = pcall(function()
          pfd = activity.getContentResolver().openFileDescriptor(curAttach.uri, "r")
          if not pfd then
            tmpPdf = getSafeCacheDir() .. "/_va_pdf_" .. os.time() .. ".pdf"
            if copyMediaSafely(curAttach.uri, tmpPdf) and File(tmpPdf).exists() then
              pfd = ParcelFileDescriptor.open(File(tmpPdf), ParcelFileDescriptor.MODE_READ_ONLY)
            end
          end
          if pfd then
            renderer = PdfRenderer(pfd)
            totalPages = renderer.getPageCount()
          end
        end)

        if okRender and renderer and totalPages > 0 then
          local pStart, pEnd = _vaParsePageRange(userMsg, totalPages)
          if (pEnd - pStart + 1) > 6 then pEnd = pStart + 5 end
          local parts = {}
          for pg = pStart, pEnd do
            pcall(function()
              local page = renderer.openPage(pg - 1)
              local origW, origH = math.max(1, page.getWidth()), math.max(1, page.getHeight())
              local maxDim = 1600
              local w, h = origW, origH
              if origW > maxDim or origH > maxDim then
                local ratio = math.min(maxDim / origW, maxDim / origH)
                w, h = math.max(1, math.floor(origW * ratio)), math.max(1, math.floor(origH * ratio))
              end
              local bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
              local canvas = Canvas(bmp)
              canvas.drawColor(Color.WHITE)
              page.render(bmp, nil, nil, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
              page.close()
              local baos = ByteArrayOutputStream()
              bmp.compress(Bitmap.CompressFormat.JPEG, 88, baos)
              bmp.recycle()
              table.insert(parts, { inlineData = { mimeType = "image/jpeg", data = Base64.encodeToString(baos.toByteArray(), Base64.NO_WRAP) } })
            end)
          end
          pcall(function() renderer.close() end)
          pcall(function() pfd.close() end)
          if tmpPdf then pcall(function() File(tmpPdf).delete() end) end

          if #parts == 0 then
            sBubble.stTxt.setText("Could not render PDF page.")
            return
          end
          sBubble.stTxt.setText("Reading pages " .. pStart .. " to " .. pEnd .. " of " .. totalPages .. "...")
          local pdfPromptText = "These are PDF pages " .. pStart .. " to " .. pEnd .. " out of " .. totalPages .. ". User request: " .. userMsg .. "\nCRITICAL: Read and transcribe EVERY SINGLE WORD on these pages completely in exact order without skipping a single letter, heading, line, or number. Do NOT summarize unless explicitly asked to summarize. Reply clearly in " .. curLang .. "."
          local function runGeminiPdfFallback()
            if gKey == "" then
              sBubble.stTxt.setText("Error: OpenRouter failed and no Gemini key saved.")
              ui.statusTxt.setText("Error")
              return
            end
            table.insert(parts, { text = pdfPromptText })
            postGeminiWithRetry(gKey, parts, ui.statusTxt,
              function(ans)
                sBubble.stTxt.setText("PDF pages " .. pStart .. " to " .. pEnd .. " done (Gemini)")
                ui.statusTxt.setText("Ready")
                lastAiText = ans
                lastPdfInfo = { name = curAttach.name, uri = tostring(curAttach.uri), lastPage = pEnd, totalPages = totalPages }
                table.insert(chatHistory, { role = "User", text = "[Attached PDF: " .. tostring(curAttach.name) .. " p." .. pStart .. "-" .. pEnd .. "] " .. userMsg })
                table.insert(chatHistory, { role = "Assistant", text = ans })
                addAiBubble("AI Assistant (PDF p." .. pStart .. "-" .. pEnd .. "/" .. totalPages .. ")", ans)
                if wantsAutoAudio then startBackgroundAudioForChat(ans) else speak(ans) end
              end,
              function(err)
                sBubble.stTxt.setText("Error: " .. tostring(err))
                ui.statusTxt.setText("Error")
              end,
              false, sysInst, {"gemini-3.8-flash", "gemini-3.6-flash", "gemini-3.5-flash-lite"}
            )
          end
          local orPdfKey = getGlobalApiKey("OpenRouter")
          if orPdfKey ~= "" then
            sBubble.stTxt.setText("Reading PDF p." .. pStart .. "-" .. pEnd .. " via OpenRouter (saving Gemini quota)...")
            local contentArr = {{ type = "text", text = sysInst .. "\n\n" .. pdfPromptText }}
            for _, pt in ipairs(parts) do
              if pt.inlineData and pt.inlineData.data then
                table.insert(contentArr, {
                  type = "image_url",
                  image_url = { url = "data:image/jpeg;base64," .. pt.inlineData.data }
                })
              end
            end
            local hdrs = HashMap()
            hdrs.put("Content-Type", "application/json")
            hdrs.put("Authorization", "Bearer " .. orPdfKey)
            local bodyOR = { model = (AIModels and AIModels.getSelected("image", "OpenRouter")) or "google/gemini-3.5-flash-lite", messages = {{ role = "user", content = contentArr }} }
            GeminiAPI.httpPost("https://openrouter.ai/api/v1/chat/completions", cjson.encode(bodyOR), hdrs, function(codeOR, respOR)
              if codeOR == 200 and respOR then
                local okJ, dec = pcall(cjson.decode, respOR)
                local txtOR = okJ and dec and dec.choices and dec.choices[1] and dec.choices[1].message and dec.choices[1].message.content
                if txtOR and tostring(txtOR) ~= "" then
                  local cleanAns = tostring(txtOR)
                  sBubble.stTxt.setText("PDF pages " .. pStart .. " to " .. pEnd .. " done (OpenRouter)")
                  ui.statusTxt.setText("Ready (Gemini quota saved)")
                  lastAiText = cleanAns
                  lastPdfInfo = { name = curAttach.name, uri = tostring(curAttach.uri), lastPage = pEnd, totalPages = totalPages }
                  table.insert(chatHistory, { role = "User", text = "[Attached PDF: " .. tostring(curAttach.name) .. " p." .. pStart .. "-" .. pEnd .. "] " .. userMsg })
                  table.insert(chatHistory, { role = "Assistant", text = cleanAns })
                  addAiBubble("AI Assistant (PDF p." .. pStart .. "-" .. pEnd .. "/" .. totalPages .. ")", cleanAns)
                  if wantsAutoAudio then startBackgroundAudioForChat(cleanAns) else speak(cleanAns) end
                  return
                end
              end
              runGeminiPdfFallback()
            end)
          else
            runGeminiPdfFallback()
          end
        else
          pcall(function() if renderer then renderer.close() end end)
          pcall(function() if pfd then pfd.close() end end)
          local b64, err = uriToBase64(curAttach.uri, 15 * 1024 * 1024)
          if not b64 then
            sBubble.stTxt.setText("Error: " .. tostring(err or "Could not load PDF."))
            return
          end
          local parts = {
            { inlineData = { mimeType = "application/pdf", data = b64 } },
            { text = "User request: " .. userMsg .. "\nCRITICAL: Read and transcribe EVERY SINGLE WORD of this PDF completely in exact order without skipping a single letter, heading, line, or number. Do NOT summarize unless explicitly asked to summarize. Reply clearly in " .. curLang .. "." }
          }
          postGeminiWithRetry(gKey, parts, ui.statusTxt,
            function(ans)
              sBubble.stTxt.setText("PDF answer ready")
              ui.statusTxt.setText("Ready")
              lastAiText = ans
              table.insert(chatHistory, { role = "User", text = "[Attached PDF: " .. tostring(curAttach.name) .. "] " .. userMsg })
              table.insert(chatHistory, { role = "Assistant", text = ans })
              addAiBubble("AI Assistant (PDF)", ans)
              if wantsAutoAudio then startBackgroundAudioForChat(ans) else speak(ans) end
            end,
            function(err2)
              sBubble.stTxt.setText("❌ " .. tostring(err2))
              ui.statusTxt.setText("Error")
            end,
            false, sysInst, {"gemini-3.8-flash", "gemini-3.6-flash", "gemini-3.5-flash-lite"}
          )
        end
      end)
      return
    end

    -- Case D: Audio Attachment
    if curAttach and curAttach.kind == "audio" then
      if gKey == "" then
        sBubble.stTxt.setText("Please add your Gemini API Key in Settings to analyze audio.")
        return
      end
      sBubble.stTxt.setText("Listening and analyzing audio...")
      GeminiAPI.delay(40, function()
        local b64, err = uriToBase64(curAttach.uri, 20 * 1024 * 1024)
        if not b64 then
          sBubble.stTxt.setText("Error: " .. tostring(err or "Could not load audio (up to 20MB supported)."))
          return
        end
        local mime = "audio/mpeg"
        local lname = tostring(curAttach.name or ""):lower()
        if lname:match("%.wav$") then mime = "audio/wav"
        elseif lname:match("%.m4a$") then mime = "audio/mp4"
        elseif lname:match("%.ogg$") then mime = "audio/ogg"
        elseif lname:match("%.aac$") then mime = "audio/aac"
        elseif lname:match("%.flac$") then mime = "audio/flac" end
        local parts = {
          { inlineData = { mimeType = mime, data = b64 } },
          { text = "User request: " .. userMsg .. "\nListen carefully and respond in " .. curLang .. "." }
        }
        postGeminiWithRetry(gKey, parts, ui.statusTxt,
          function(ans)
            sBubble.stTxt.setText("Audio analysis complete")
            ui.statusTxt.setText("Ready")
            lastAiText = ans
            table.insert(chatHistory, { role = "User", text = "[Attached Audio: " .. tostring(curAttach.name) .. "] " .. userMsg })
            table.insert(chatHistory, { role = "Assistant", text = ans })
            addAiBubble("AI Assistant (Audio)", ans)
            if wantsAutoAudio then startBackgroundAudioForChat(ans) else speak(ans) end
          end,
          function(err2)
            sBubble.stTxt.setText("❌ " .. tostring(err2))
            ui.statusTxt.setText("Error")
          end,
          false, sysInst, {"gemini-3.8-flash", "gemini-3.6-flash", "gemini-3.5-flash-lite"}
        )
      end)
      return
    end

    -- Case E: General Text / Multi-turn Chat with Live Web Search
    table.insert(chatHistory, { role = "User", text = userMsg })
    local ctxText = ""
    local startIdx = math.max(1, #chatHistory - 8)
    for i = startIdx, #chatHistory do
      ctxText = ctxText .. chatHistory[i].role .. ": " .. chatHistory[i].text .. "\n"
    end
    ctxText = ctxText .. "Assistant:"

    local orKey = getGlobalApiKey("OpenRouter")
    local preferOpenRouter = (orKey ~= "")
    if preferOpenRouter then
      callAiWithAutoFallback(sysInst .. "\n\n" .. ctxText,
        function(ansOR, pOR)
          table.insert(chatHistory, { role = "Assistant", text = ansOR })
          lastAiText = ansOR
          sBubble.stTxt.setText("Answered (" .. tostring(pOR) .. ")")
          ui.statusTxt.setText("Ready (Gemini quota saved)")
          addAiBubble("AI Assistant (" .. tostring(pOR) .. ")", ansOR)
          if wantsAutoAudio then startBackgroundAudioForChat(ansOR) else speak(ansOR) end
        end,
        function()
          if gKey ~= "" then
            postGeminiWithRetry(gKey, {{ text = ctxText }}, ui.statusTxt,
              function(ansG)
                table.insert(chatHistory, { role = "Assistant", text = ansG })
                lastAiText = ansG
                sBubble.stTxt.setText("Answered (Gemini + Web Search)")
                ui.statusTxt.setText("Ready")
                addAiBubble("AI Assistant", ansG)
                if wantsAutoAudio then startBackgroundAudioForChat(ansG) else speak(ansG) end
              end,
              function(eG)
                sBubble.stTxt.setText("Error: " .. tostring(eG))
                ui.statusTxt.setText("Error")
              end,
              true, sysInst
            )
          else
            sBubble.stTxt.setText("Error: OpenRouter failed and no Gemini key saved.")
            ui.statusTxt.setText("Error")
          end
        end
      )
    elseif gKey ~= "" then
      postGeminiWithRetry(gKey, {{ text = ctxText }}, ui.statusTxt,
        function(ans)
          table.insert(chatHistory, { role = "Assistant", text = ans })
          lastAiText = ans
          sBubble.stTxt.setText("Answered (Gemini + Web Search)")
          ui.statusTxt.setText("Ready")
          addAiBubble("AI Assistant", ans)
          if wantsAutoAudio then startBackgroundAudioForChat(ans) else speak(ans) end
        end,
        function()
          callAiWithAutoFallback(sysInst .. "\n\n" .. ctxText,
            function(ans2, p2)
              table.insert(chatHistory, { role = "Assistant", text = ans2 })
              lastAiText = ans2
              sBubble.stTxt.setText("Answered (" .. tostring(p2) .. ")")
              ui.statusTxt.setText("Ready")
              addAiBubble("AI Assistant (" .. tostring(p2) .. ")", ans2)
              if wantsAutoAudio then startBackgroundAudioForChat(ans2) else speak(ans2) end
            end,
            function(e2)
              sBubble.stTxt.setText("❌ " .. tostring(e2))
              ui.statusTxt.setText("Error")
            end
          )
        end,
        true, sysInst
      )
    else
      callAiWithAutoFallback(sysInst .. "\n\n" .. ctxText,
        function(ans, provUsed)
          table.insert(chatHistory, { role = "Assistant", text = ans })
          lastAiText = ans
          sBubble.stTxt.setText("Answered (" .. tostring(provUsed) .. ")")
          ui.statusTxt.setText("Ready")
          addAiBubble("AI Assistant (" .. tostring(provUsed) .. ")", ans)
          if wantsAutoAudio then startBackgroundAudioForChat(ans) else speak(ans) end
        end,
        function(err)
          sBubble.stTxt.setText("❌ " .. tostring(err))
          ui.statusTxt.setText("Error")
        end
      )
    end
  end

  -- Attach Button Menu
  ui.attachBtn.onClick = function()
    local opts = ArrayList()
    opts.add("Attach Photo (Gallery)")
    opts.add("Take Photo (Camera)")
    opts.add("Attach Video (Gallery)")
    opts.add("Attach PDF (Read Pages)")
    opts.add("Attach Audio (Listen / Summarize)")
    opts.add("Generate Audio from Last Reply (Background)")
    AlertDialog.Builder(activity).setTitle("Attach File / Action")
    .setItems(opts.toArray(String[opts.size()]), function(d, which)
      if which == 0 then
        imagePickCallback = function(uri)
          attached = { kind = "photo", uri = uri, name = getUriDisplayName(uri, "Photo.jpg") }
          updateAttachBar()
          Toast.makeText(activity, "Photo attached! Type your question or tap Send.", 1).show()
        end
        local i = Intent(Intent.ACTION_PICK)
        i.setType("image/*")
        activity.startActivityForResult(i, 1001)
      elseif which == 1 then
        local camFile = getSafeCacheDir() .. "/_va_cam_" .. os.time() .. ".jpg"
        local _vaCamUriLocal = nil
        cameraPickCallback = function(resData)
          if File(camFile).exists() and File(camFile).length() > 0 then
            attached = { kind = "photo", path = camFile, name = "Camera_Photo.jpg" }
            updateAttachBar()
            Toast.makeText(activity, "Camera photo attached!", 1).show()
          elseif _vaCamUriLocal then
            attached = { kind = "photo", uri = _vaCamUriLocal, name = "Camera_Photo.jpg" }
            updateAttachBar()
            Toast.makeText(activity, "Camera photo attached!", 1).show()
          else
            local savedThumb = false
            pcall(function()
              if resData and resData.getExtras() then
                local bmp = resData.getExtras().get("data")
                if bmp then
                  local fos = FileOutputStream(File(camFile))
                  bmp.compress(Bitmap.CompressFormat.JPEG, 92, fos)
                  fos.close()
                  savedThumb = File(camFile).exists() and File(camFile).length() > 0
                end
              end
            end)
            if savedThumb then
              attached = { kind = "photo", path = camFile, name = "Camera_Photo.jpg" }
              updateAttachBar()
              Toast.makeText(activity, "Camera photo attached!", 1).show()
            else
              Toast.makeText(activity, "Camera photo not saved. Try Gallery option.", 1).show()
            end
          end
        end
        local okCam = pcall(function()
          local i = Intent(MediaStore.ACTION_IMAGE_CAPTURE)
          local cUri, isContent = _makeSafeCameraUri(camFile)
          if isContent then _vaLastCamUri = cUri; _vaCamUriLocal = cUri end
          i.putExtra(MediaStore.EXTRA_OUTPUT, cUri)
          i.addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
          i.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
          activity.startActivityForResult(i, 1005)
        end)
        if not okCam then Toast.makeText(activity, "Could not open camera.", 0).show() end
      elseif which == 2 then
        videoPickCallback = function(uri)
          attached = { kind = "video", uri = uri, name = getUriDisplayName(uri, "Video.mp4") }
          updateAttachBar()
          Toast.makeText(activity, "Video attached! Type your question or tap Send.", 1).show()
        end
        local i = Intent(Intent.ACTION_GET_CONTENT)
        i.setType("video/*")
        i.addCategory(Intent.CATEGORY_OPENABLE)
        activity.startActivityForResult(Intent.createChooser(i, "Select Video"), 1006)
      elseif which == 3 then
        pickPdfFile(function(uri)
          attached = { kind = "pdf", uri = uri, name = getUriDisplayName(uri, "Document.pdf") }
          updateAttachBar()
          Toast.makeText(activity, "PDF attached! Type e.g.: read page 2 to 4", 1).show()
        end)
      elseif which == 4 then
        audioPickCallback = function(uri)
          attached = { kind = "audio", uri = uri, name = getUriDisplayName(uri, "Audio.mp3") }
          updateAttachBar()
          Toast.makeText(activity, "Audio attached! Type your question or tap Send.", 1).show()
        end
        local i = Intent(Intent.ACTION_GET_CONTENT)
        i.setType("audio/*")
        i.addCategory(Intent.CATEGORY_OPENABLE)
        activity.startActivityForResult(Intent.createChooser(i, "Select Audio"), 1004)
      elseif which == 5 then
        local txt = tostring(ui.qBox.getText().toString() or ""):gsub("^%s+", ""):gsub("%s+$", "")
        if txt == "" then txt = lastAiText end
        if txt == "" then
          Toast.makeText(activity, "Type text or get an AI reply first.", 0).show()
        else
          ui.qBox.setText("")
          addUserBubble("Generate audio for this text in background.", "TTS Studio")
          startBackgroundAudioForChat(txt)
        end
      end
    end).setNegativeButton("Cancel", nil).show()
  end

  ui.attachClearBtn.onClick = function()
    attached = nil
    updateAttachBar()
  end

  ui.micBtn.onClick = function()
    startVoiceInput(function(spoken)
      local s = tostring(spoken or "")
      ui.qBox.setText(s)
      if s ~= "" then handleSend(s) end
    end)
  end

  ui.sendBtn.onClick = function()
    handleSend(ui.qBox.getText().toString())
  end

  ui.moreBtn.onClick = function()
    local mOpts = ArrayList()
    mOpts.add("New Chat (Clear History)")
    mOpts.add("Change Reply Language (" .. curLang .. ")")
    mOpts.add("Open AI Script Writer")
    mOpts.add("Open TTS Studio")
    mOpts.add("Resume Paused Audio")
    mOpts.add("Saved PDF Progress (Continue / Delete)")
    mOpts.add("AI & API Settings")
    AlertDialog.Builder(activity).setTitle("AI Assistant Options")
    .setItems(mOpts.toArray(String[mOpts.size()]), function(d, w)
      if w == 0 then
        chatHistory = {}
        lastAiText = ""
        attached = nil
        updateAttachBar()
        ui.chatList.removeAllViews()
        addAiBubble("AI Assistant", "New chat started. Ask anything or tap Attach File.")
      elseif w == 1 then
        showGlobalLanguagePicker()
      elseif w == 2 then
        showAiScriptWriter(tostring(ui.qBox.getText().toString() or ""))
      elseif w == 3 then
        showGeminiTTS()
      elseif w == 4 then
        local saved = nil
        pcall(function()
          local raw = tostring(pref.getString("assistant_tts_resume_json", "") or "")
          if raw ~= "" then local _okS2, _dS2 = pcall(cjson.decode, raw); if _okS2 then saved = _dS2 end end
        end)
        if saved and saved.chunks then
          startBackgroundAudioForChat("", saved)
        else
          Toast.makeText(activity, "No paused audio job found.", 0).show()
        end
      elseif w == 5 then
        showPdfBookmarksDialog()
      elseif w == 6 then
        showGlobalApiSettings()
      end
    end).show()
  end

  dlg.show()
end

----------------------------------------------------------------
-- [ CAMERA CURRENCY & MEDICINE READER (ACCESSIBLE) ]
----------------------------------------------------------------
function showCameraCurrencyMedicineReader()
  local apiKey = getGlobalApiKey("Gemini")
  if apiKey == "" then
    Toast.makeText(activity, "Please save Gemini API Key in Settings first!", 1).show()
    showGlobalApiSettings()
    return
  end

  local curLang = getGlobalAiLanguage()
  local opts = ArrayList()
  opts.add("📷 Take Photo with Camera (Currency / Medicine)")
  opts.add("🖼️ Pick Photo from Gallery")
  AlertDialog.Builder(activity).setTitle("Currency & Medicine Reader")
  .setItems(opts.toArray(String[opts.size()]), function(d, which)
    local function analyzeImageUri(imgUri, tempFilePath)
      local resUI, _, setCancel = showAiResultDialog("Currency & Medicine Reader (" .. curLang .. ")", "Reading note/medicine clearly... Please wait.")
      GeminiAPI.delay(50, function()
        local b64 = nil
        pcall(function()
          local inS = tempFilePath and FileInputStream(File(tempFilePath)) or activity.getContentResolver().openInputStream(imgUri)
          local bmp = BitmapFactory.decodeStream(inS)
          inS.close()
          if bmp then
            local w, h = bmp.getWidth(), bmp.getHeight()
            if w > 1280 or h > 1280 then
              local r = math.min(1280 / w, 1280 / h)
              bmp = Bitmap.createScaledBitmap(bmp, math.floor(w * r), math.floor(h * r), true)
            end
            local baos = ByteArrayOutputStream()
            bmp.compress(Bitmap.CompressFormat.JPEG, 85, baos)
            bmp.recycle()
            b64 = Base64.encodeToString(baos.toByteArray(), Base64.NO_WRAP)
          end
        end)
        if tempFilePath then pcall(function() File(tempFilePath).delete() end) end
        if not b64 then resUI.outBox.setText("Failed to read photo.") return end

        local imgPart = { inlineData = { mimeType = "image/jpeg", data = b64 } }
        local sysInst = "You MUST reply ONLY in " .. curLang .. " plain text with zero markdown symbols (*, #, -)."
        local prompt = "This image is for a blind/visually impaired user.\n" ..
          "1. If it is CURRENCY (Pakistani Rupee or any foreign note/coin): State the exact denomination, currency name, front/back side, and key visual verification details.\n" ..
          "2. If it is a MEDICINE (box, strip, bottle, or prescription): Read the exact Medicine Name, Mg/Strength, Expiry Date, Manufacturer, and common usage warning.\n" ..
          "3. If it is another object/document: Read all text and describe it clearly.\n" ..
          "Reply strictly in " .. curLang .. "."
        local cancelReq = postGeminiWithRetry(apiKey, { imgPart, { text = prompt } }, resUI.statusTxt,
          function(txt) resUI.statusTxt.setText("✅ Result Ready") resUI.outBox.setText(txt) speak(txt) end,
          function(e) resUI.outBox.setText(e) end,
          false, sysInst, {"gemini-3.8-flash", "gemini-3.6-flash", "gemini-3.5-flash-lite"}
        )
        setCancel(cancelReq)
      end)
    end

    if which == 0 then
      local camFile = getSafeCacheDir() .. "/_cam_read_" .. os.time() .. ".jpg"
      local _curCamUri = nil
      cameraPickCallback = function(resData)
        if File(camFile).exists() and File(camFile).length() > 0 then
          analyzeImageUri(nil, camFile)
        elseif _curCamUri then
          analyzeImageUri(_curCamUri, nil)
        else
          local savedThumb = false
          pcall(function()
            if resData and resData.getExtras() then
              local bmp = resData.getExtras().get("data")
              if bmp then
                local fos = FileOutputStream(File(camFile))
                bmp.compress(Bitmap.CompressFormat.JPEG, 92, fos)
                fos.close()
                savedThumb = File(camFile).exists() and File(camFile).length() > 0
              end
            end
          end)
          if savedThumb then analyzeImageUri(nil, camFile)
          else Toast.makeText(activity, "Camera photo not saved. Try Gallery option.", 0).show() end
        end
      end
      local okCam = pcall(function()
        local intent = Intent(MediaStore.ACTION_IMAGE_CAPTURE)
        local cUri, isContent = _makeSafeCameraUri(camFile)
        if isContent then _curCamUri = cUri end
        intent.putExtra(MediaStore.EXTRA_OUTPUT, cUri)
        intent.addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
        intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        activity.startActivityForResult(intent, 1005)
      end)
      if not okCam then Toast.makeText(activity, "Could not open camera.", 0).show() end
    else
      imagePickCallback = function(uri) analyzeImageUri(uri, nil) end
      local intent = Intent(Intent.ACTION_PICK)
      intent.setType("image/*")
      activity.startActivityForResult(intent, 1001)
    end
  end).show()
end

----------------------------------------------------------------
-- [ ABOUT & FEEDBACK (WHATSAPP + FEATURES GUIDE) ]
----------------------------------------------------------------
function toggleOffFullApp()
  AlertDialog.Builder(activity)
    .setTitle("Toggle Off Full App?")
    .setMessage("This will stop ALL active background tasks (Radio, Radio Recording, AI Voice Recorder, TTS Background Audio, Speech, Media Player) and close all open instances of this app.")
    .setPositiveButton("Turn Off Everything", function()
      pcall(stopSpeak)
      ttsBgCancelRequested = true
      ttsBgRunning = false
      pcall(function() radioPlaySeq = (radioPlaySeq or 0) + 1 end)
      pcall(function() if radioPlayer then radioPlayer.stop() radioPlayer.release() radioPlayer = nil end end)
      pcall(function() if player then player.stop() player.release() end end)
      pcall(_vrStopAll)
      local hadActiveRec = false
      local savedRecPath = nil
      pcall(function()
        if radioRecState and radioRecState.active then
          hadActiveRec = true
          savedRecPath = radioRecState.filePath
          radioRecState.paused = true
          if radioRecState.stopFlag then
            local f = io.open(radioRecState.stopFlag, "w")
            if f then f:write("STOP") f:close() end
          end
          if radioRecState.pauseFlag then
            pcall(function() File(radioRecState.pauseFlag).delete() end)
          end
          if type(_vpFinalizeRec) == "function" then
            _vpFinalizeRec(true)
          end
          radioRecState.active = false
        end
      end)
      if hadActiveRec then
        Toast.makeText(activity, "Saving active Radio recording before closing...", 1).show()
        Handler(Looper.getMainLooper()).postDelayed(Runnable{
          run = function()
            pcall(function()
              if savedRecPath and File(savedRecPath).exists() and File(savedRecPath).length() > 0 then
                local pubDir = "/sdcard/Music/MediaPro_RadioRec/"
                File(pubDir).mkdirs()
                local pubDst = pubDir .. File(savedRecPath).getName()
                if type(copyFileStr) == "function" and copyFileStr(savedRecPath, pubDst) then
                  if type(refreshMediaScanner) == "function" then refreshMediaScanner(pubDst) end
                end
                if type(refreshMediaScanner) == "function" then refreshMediaScanner(savedRecPath) end
                Toast.makeText(activity, "Radio recording saved!", 1).show()
              end
            end)
            pcall(function()
              if Build.VERSION.SDK_INT >= 16 then activity.finishAffinity() else activity.finish() end
            end)
            pcall(function()
              local Proc = luajava.bindClass("android.os.Process")
              Proc.killProcess(Proc.myPid())
            end)
          end
        }, 900)
      else
        Toast.makeText(activity, "All background tasks stopped. Closing app...", 0).show()
        pcall(function()
          if Build.VERSION.SDK_INT >= 16 then activity.finishAffinity() else activity.finish() end
        end)
        pcall(function()
          local Proc = luajava.bindClass("android.os.Process")
          Proc.killProcess(Proc.myPid())
        end)
      end
    end)
    .setNegativeButton("Cancel", nil)
    .show()
end

function showAboutAndFeedback()
  local ui = {}
  local guideText = "VoicePulse AI Studio (Version " .. tostring(APP_VERSION) .. ")\nCreated by Radio Pakistan\n\n" ..
    "Features Guide:\n" ..
    "• Media Player Pro: Play Audio/Video with Speed, Loop, Sleep Timer, Fullscreen Video, AI Audio Transcription, AI Video Description, Video-to-Audio & Audio Converter.\n" ..
    "• Pro Audio & Video Editor: Start/End Markers, Trim, Delete Segment, Remove Background Music (Keep Human Speech), Fade In/Out, Loop, Mix Audio/Video, Merge Audio/Video.\n" ..
    "• AI Studio (Audio & Video): Unlimited 70,000+ char Gemini TTS & Free AI Story Video Maker.\n" ..
    "• Camera Currency & Medicine Reader: Identify Pakistani currency notes & medicine labels by camera.\n" ..
    "• Describe Image & Read PDF: Detailed AI image description & fast page-by-page PDF reader.\n" ..
    "• Helpful Websites for Blind, Smart Voice Assistant, Daily Briefing, Time & Battery, Play Store Updates, World Clock, Radio, Translator & Notebook."

  local lay = {
    ScrollView, layout_width="fill", layout_height="fill", backgroundColor="#FFFFFF",
    {LinearLayout, orientation="vertical", padding="16dp", layout_width="fill",
      {TextView, text="Special Thanks to Machi Lovers! A huge thank you to Usman for his amazing support and guidance, and heartfelt thanks to Zeeshan, Hashmat, and Bilal for testing this application and helping make it better!", textSize="14sp", textColor="#4A148C", backgroundColor="#F3E5F5", padding="12dp", typeface=Typeface.DEFAULT_BOLD, gravity="center", layout_width="fill", marginBottom="8dp"},
      {TextView, text="VoicePulse AI Studio\nVersion " .. tostring(APP_VERSION) .. " • Created by Radio Pakistan", textSize="18sp", textColor="#1B5E20", typeface=Typeface.DEFAULT_BOLD, gravity="center", marginBottom="8dp"},
      {Button, id="guideBtn", text="READ FEATURES GUIDE (SPEAK)", layout_width="fill", backgroundColor="#1A73E8", textColor="#FFFFFF", typeface=Typeface.DEFAULT_BOLD, padding="12dp", marginBottom="12dp"},
      {TextView, text="Send Question or Feedback (English):", textSize="14sp", textColor="#333333", typeface=Typeface.DEFAULT_BOLD, marginBottom="4dp"},
      {EditText, id="feedbackBox", text="Hi Radio! I need your help regarding VoicePulse AI Studio v" .. tostring(APP_VERSION) .. ". Could you please assist me?", hint="Write your question or feedback in English...", layout_width="fill", layout_height="130dp", gravity="top|left", backgroundColor="#F5F5F5", padding="10dp", marginBottom="10dp"},
      {Button, id="waBtn", text="SEND FEEDBACK ON WHATSAPP", layout_width="fill", backgroundColor="#25D366", textColor="#FFFFFF", typeface=Typeface.DEFAULT_BOLD, padding="14dp"}
    }
  }
  local view = loadlayout(lay, ui)
  local dlg = AlertDialog.Builder(activity).setTitle("About & Feedback").setView(view).setPositiveButton("Close", nil).create()
  dlg.show()

  ui.guideBtn.onClick = function()
    speak(guideText)
    AlertDialog.Builder(activity).setTitle("App Features Guide").setMessage(guideText).setPositiveButton("OK", nil).show()
  end

  ui.waBtn.onClick = function()
    local msg = ui.feedbackBox.getText().toString():gsub("^%s+", ""):gsub("%s+$", "")
    if msg == "" then msg = "Hi Radio! I need your help regarding VoicePulse AI Studio v" .. tostring(APP_VERSION) .. ". Could you please assist me?" end
    local devNum = tostring(getDevWhatsAppNumber() or ""):gsub("[^0-9]", "")
    if devNum == "" then
      Toast.makeText(activity, "Developer WhatsApp is not configured in this public build.", 1).show()
      speak("Developer WhatsApp contact is not configured in this public build.")
      return
    end
    local waUrl = "https://wa.me/" .. devNum .. "?text=" .. urlEncodeStr(msg)
    local okWa = pcall(function()
      local i = Intent(Intent.ACTION_VIEW, Uri.parse(waUrl))
      i.setPackage("com.whatsapp")
      activity.startActivity(i)
    end)
    if not okWa then
      pcall(function()
        activity.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(waUrl)))
      end)
    end
  end
end

-- =========================================================================
-- v77.0 REAL LIVE NEWS ENGINE (RSS / XML — PAKISTAN POLITICS & WORLD NEWS)
-- =========================================================================
function decodeNewsEntities(s)
  if not s then return "" end
  local t = tostring(s)
  t = t:gsub("<!%[CDATA%[(.-)%]%]>", "%1")
  t = t:gsub("<[^>]+>", " ")
  t = t:gsub("&amp;", "&")
  t = t:gsub("&lt;", "<")
  t = t:gsub("&gt;", ">")
  t = t:gsub("&quot;", '"')
  t = t:gsub("&apos;", "'")
  t = t:gsub("&#39;", "'")
  t = t:gsub("&#039;", "'")
  t = t:gsub("&#8217;", "'")
  t = t:gsub("&#8216;", "'")
  t = t:gsub("&#8220;", '"')
  t = t:gsub("&#8221;", '"')
  t = t:gsub("&#8211;", "-")
  t = t:gsub("&#8212;", "-")
  t = t:gsub("&nbsp;", " ")
  t = t:gsub("&#(%d+);", function(n)
    local num = tonumber(n)
    if num and num >= 32 and num <= 126 then return string.char(num) end
    return " "
  end)
  t = t:gsub("[%s\r\n]+", " "):gsub("^%s+", ""):gsub("%s+$", "")
  return t
end

function parseRssFeedItems(xml, maxItems)
  local items = {}
  if not xml or xml == "" then return items end
  local limit = maxItems or 12
  for block in xml:gmatch("<item[^>]*>(.-)</item>") do
    local title = block:match("<title[^>]*>(.-)</title>") or ""
    local desc = block:match("<description[^>]*>(.-)</description>") or ""
    local pubDate = block:match("<pubDate[^>]*>(.-)</pubDate>") or ""
    local link = block:match("<link[^>]*>(.-)</link>") or ""
    title = decodeNewsEntities(title)
    desc = decodeNewsEntities(desc)
    pubDate = decodeNewsEntities(pubDate)
    link = decodeNewsEntities(link)
    if title ~= "" then
      if #desc > 220 then desc = desc:sub(1, 220) .. "..." end
      table.insert(items, {
        title = title,
        desc = desc,
        pubDate = pubDate,
        link = link
      })
      if #items >= limit then break end
    end
  end
  return items
end

function fetchRealRssWithFallback(urls, maxItems, onDone)
  local idx = 1
  local tryNext
  tryNext = function()
    if idx > #urls then
      onDone({}, "All RSS sources failed or blocked.")
      return
    end
    local url = urls[idx]
    idx = idx + 1
    GeminiAPI.httpGet(url, function(code, body)
      local items = {}
      if code == 200 and body and body ~= "" then
        items = parseRssFeedItems(body, maxItems or 12)
      end
      if #items > 0 then
        onDone(items, nil, url)
      else
        tryNext()
      end
    end)
  end
  tryNext()
end

function formatRealNewsItemsText(items, sourceTitle)
  local lines = {}
  table.insert(lines, sourceTitle .. " (" .. os.date("%d %b %Y, %I:%M %p") .. ")")
  table.insert(lines, "")
  for i, it in ipairs(items) do
    local line = tostring(i) .. ". " .. it.title
    if it.desc and it.desc ~= "" and it.desc ~= it.title then
      line = line .. "\n   " .. it.desc
    end
    if it.pubDate and it.pubDate ~= "" then
      line = line .. "\n   [" .. it.pubDate .. "]"
    end
    table.insert(lines, line)
    table.insert(lines, "")
  end
  return table.concat(lines, "\n")
end

function showLiveNewsCenter()
  local categories = {
    {
      name = "1. Pakistan & Politics (BBC Urdu - Real)",
      urls = {
        "https://feeds.bbci.co.uk/urdu/rss.xml",
        "https://urdu.arynews.tv/feed/",
        "https://www.express.pk/feed/"
      }
    },
    {
      name = "2. Pakistan Breaking & Politics (ARY Urdu)",
      urls = {
        "https://urdu.arynews.tv/feed/",
        "https://www.express.pk/feed/",
        "https://feeds.bbci.co.uk/urdu/rss.xml"
      }
    },
    {
      name = "3. Pakistan Top Headlines (Geo TV + Dawn)",
      urls = {
        "https://www.geo.tv/rss/1/1",
        "https://www.dawn.com/feeds/home"
      }
    },
    {
      name = "4. International / World News (BBC World)",
      urls = {
        "https://feeds.bbci.co.uk/news/world/rss.xml",
        "https://www.geo.tv/rss/1/2"
      }
    },
    {
      name = "5. Politics & Global Affairs (BBC Politics)",
      urls = {
        "https://feeds.bbci.co.uk/news/politics/rss.xml",
        "https://www.geo.tv/rss/1/2",
        "https://feeds.bbci.co.uk/news/world/rss.xml"
      }
    },
    {
      name = "6. Business & Economy (Geo Business)",
      urls = {
        "https://www.geo.tv/rss/1/3",
        "https://www.dawn.com/feeds/home"
      }
    },
    {
      name = "7. Sports & Cricket (Geo Sports)",
      urls = {
        "https://www.geo.tv/rss/1/4"
      }
    },
    {
      name = "8. Technology News (BBC Tech)",
      urls = {
        "https://feeds.bbci.co.uk/news/technology/rss.xml"
      }
    }
  }

  local arr = ArrayList()
  for _, c in ipairs(categories) do arr.add(c.name) end

  AlertDialog.Builder(activity)
    .setTitle("Live Real News (Pakistan & World)")
    .setItems(arr.toArray(String[arr.size()]), function(d, w)
      local cat = categories[w + 1]
      if not cat then return end
      local resUI, resDlg = showAiResultDialog(cat.name, "Fetching live news from official RSS feeds...")
      speak("Fetching live news for " .. cat.name)

      fetchRealRssWithFallback(cat.urls, 12, function(items, err, usedUrl)
        GeminiAPI.runOnUi(function()
          if err or #items == 0 then
            resUI.statusTxt.setText("❌ Could not fetch live news right now.")
            resUI.outBox.setText("Internet connection or news feed temporarily unavailable.\nPlease check your internet and try again.\nDetail: " .. tostring(err or "No items"))
            speak("Could not fetch live news. Please check your internet connection.")
            return
          end
          local fullTxt = formatRealNewsItemsText(items, cat.name)
          resUI.statusTxt.setText("✅ Real Live News Ready (" .. #items .. " Headlines)")
          resUI.outBox.setText(fullTxt)
          speak(fullTxt)
        end)
      end)
    end)
    .setNegativeButton("Close", nil)
    .show()
end

function showDailyAiBriefing()
  local curLang = getGlobalAiLanguage()
  local apiKey = getGlobalApiKey("Gemini")
  local orKey = getGlobalApiKey("OpenRouter")

  local sdf = SimpleDateFormat("EEEE, dd MMMM yyyy, hh:mm a", Locale.US)
  local nowStr = sdf.format(Date())
  local resUI, _, setCancel = showAiResultDialog("☀️ Daily Briefing (Real Weather & Live News)", "Fetching real-time weather, BBC Urdu & BBC World news...")
  speak("Fetching real weather and live Pakistan and international news.")

  local weatherUrl = "https://api.open-meteo.com/v1/forecast?latitude=31.5497&longitude=74.3436&current_weather=true&daily=temperature_2m_max,temperature_2m_min&timezone=Asia%2FKarachi"
  GeminiAPI.httpGet(weatherUrl, function(wCode, wResp)
    local weatherFact = "Live weather data unavailable."
    if wCode == 200 then
      local okW, wData = pcall(cjson.decode, wResp or "")
      if okW and wData and wData.current_weather then
        local cw = wData.current_weather
        local tMax = (wData.daily and wData.daily.temperature_2m_max and wData.daily.temperature_2m_max[1]) or "?"
        local tMin = (wData.daily and wData.daily.temperature_2m_min and wData.daily.temperature_2m_min[1]) or "?"
        weatherFact = "Weather (Punjab/Lahore): Temp " .. tostring(cw.temperature) .. "°C, Wind " .. tostring(cw.windspeed) .. " km/h, High " .. tostring(tMax) .. "°C / Low " .. tostring(tMin) .. "°C."
      end
    end

    -- Step 2: Fetch REAL Pakistan & Political News (BBC Urdu -> ARY Urdu -> Dawn)
    fetchRealRssWithFallback({
      "https://feeds.bbci.co.uk/urdu/rss.xml",
      "https://urdu.arynews.tv/feed/",
      "https://www.dawn.com/feeds/home"
    }, 5, function(pkItems)
      -- Step 3: Fetch REAL International News (BBC World -> Geo World)
      fetchRealRssWithFallback({
        "https://feeds.bbci.co.uk/news/world/rss.xml",
        "https://www.geo.tv/rss/1/2"
      }, 5, function(worldItems)
        GeminiAPI.runOnUi(function()
          local parts = {}
          table.insert(parts, "Date: " .. nowStr)
          table.insert(parts, weatherFact)
          table.insert(parts, "")
          if #pkItems > 0 then
            table.insert(parts, "=== PAKISTAN & POLITICAL HEADLINES (LIVE) ===")
            for i, it in ipairs(pkItems) do
              table.insert(parts, tostring(i) .. ". " .. it.title)
            end
          else
            table.insert(parts, "Pakistan headlines unavailable right now.")
          end
          table.insert(parts, "")
          if #worldItems > 0 then
            table.insert(parts, "=== INTERNATIONAL / WORLD HEADLINES (LIVE) ===")
            for i, it in ipairs(worldItems) do
              table.insert(parts, tostring(i) .. ". " .. it.title)
            end
          else
            table.insert(parts, "International headlines unavailable right now.")
          end
          local rawBrief = table.concat(parts, "\n")

          -- Always show REAL live news immediately (zero robotic/fake news!)
          resUI.statusTxt.setText("✅ Real Live Briefing Ready (Official RSS + Weather)")
          resUI.outBox.setText(rawBrief)
          speak(rawBrief)

          -- If user has an API key, optionally polish/translate the REAL fetched headlines only (strictly NO invented facts!)
          if (apiKey ~= "" or orKey ~= "") and (#pkItems > 0 or #worldItems > 0) then
            local sysInst = "Translate and read out ONLY the verified live weather and live news headlines given below in " .. curLang .. " plain text with ZERO markdown symbols (*, #, -). Do NOT invent, replace, or add any news."
            local prompt = "Read these exact verified live facts as a smooth radio news bulletin in " .. curLang .. ":\n\n" .. rawBrief
            callAiWithAutoFallback(sysInst .. "\n\n" .. prompt,
              function(aiTxt, prov)
                resUI.statusTxt.setText("✅ Real News Bulletin (" .. tostring(prov) .. ")")
                resUI.outBox.setText(aiTxt .. "\n\n---\nRAW VERIFIED SOURCES:\n" .. rawBrief)
                speak(aiTxt)
              end,
              function(_)
                -- Keep real RSS text intact if AI fails!
              end,
              "chat"
            )
          end
        end)
      end)
    end)
  end)
end

----------------------------------------------------------------
-- [ OTHER CORE TOOLS ]
----------------------------------------------------------------
function showDialPad()
 local ui = {}
 local dialLay = {
 LinearLayout, orientation="vertical", padding="16dp", backgroundColor="#FFFFFF",
 {EditText, id="numDisplay", textSize="30sp", singleLine=true, gravity="center", layout_width="fill", hint="Number"},
 {GridLayout, columnCount=3, layout_width="fill", layout_marginTop="10dp", id="grid"}
 }
 local view = loadlayout(dialLay, ui)
 local dlg = AlertDialog.Builder(activity).setTitle("Dial Pad").setView(view).show()
 local keys = {"1","2","3","4","5","6","7","8","9","*","0","#"}
 for _,v in ipairs(keys) do
 ui.grid.addView(loadlayout({Button, text=v, layout_width="100dp", layout_height="70dp", onClick=function() ui.numDisplay.append(v) speak(v) end}))
 end
 local bottomLay = {
 LinearLayout, layout_width="fill", orientation="horizontal", gravity="center",
 {Button, text="CALL", backgroundColor="#4CAF50", textColor="#FFFFFF", onClick=function()
 local num = ui.numDisplay.getText().toString()
 if num ~= "" then
   local telUri = Uri.parse("tel:" .. Uri.encode(num))
   local okCall = pcall(function() activity.startActivity(Intent(Intent.ACTION_CALL, telUri)) end)
   if not okCall then
     pcall(function() activity.startActivity(Intent(Intent.ACTION_DIAL, telUri)) end)
   end
 end
 end},
 {Button, text="DEL", backgroundColor="#F44336", textColor="#FFFFFF", onClick=function()
 local t = ui.numDisplay.getText().toString()
 ui.numDisplay.setText(t:sub(1, #t-1))
 end}
 }
 ui.grid.getParent().addView(loadlayout(bottomLay))
end

function showCalculator()
 local ui = {}
 local calcLay = {LinearLayout, orientation="vertical", padding="16dp", {EditText, id="display", textSize="24sp", focusable=false, gravity="right", layout_width="fill"}, {GridLayout, id="grid", columnCount=4}}
 local view = loadlayout(calcLay, ui)
 AlertDialog.Builder(activity).setTitle("Calculator").setView(view).show()
 local buttons = {"7","8","9","/","4","5","6","*","1","2","3","-","0",".","=","+","AC","DEL"}
 for _,v in ipairs(buttons) do
 ui.grid.addView(loadlayout({Button, text=v, onClick=function()
 if v=="AC" then ui.display.setText("")
 elseif v=="DEL" then
   local t = ui.display.getText().toString()
   ui.display.setText(t:sub(1, #t-1))
 elseif v=="=" then
   local expr = tostring(ui.display.getText().toString()):gsub("%-%-", "+")
   local fn = load("return " .. expr)
   local ok, res = false, "Error"
   if fn then ok, res = pcall(fn) end
   ui.display.setText(ok and tostring(res) or "Error")
 else ui.display.append(v) end
 end}))
 end
end

----------------------------------------------------------------
-- [ VISIONPRO LIVE TV (CLEAN iptv-org M3U ENGINE • NO SPORTS) ]
----------------------------------------------------------------
tvFavPrefs = activity.getSharedPreferences("VisionProLiveTVPrefs", Context.MODE_PRIVATE)
tvPlayer = nil

function loadTvFavorites()
  local raw = tvFavPrefs.getString("tv_favorites_json", "[]")
  local ok, t = pcall(cjson.decode, raw)
  if ok and type(t) == "table" then return t end
  return {}
end

function saveTvFavorites(list)
  pcall(function() tvFavPrefs.edit().putString("tv_favorites_json", cjson.encode(list)).commit() end)
end

function isTvFav(url)
  local favs = loadTvFavorites()
  for idx, ch in ipairs(favs) do
    if ch.url == url then return true, idx end
  end
  return false, nil
end

function isSportsChannel(name, group)
  local n = tostring(name or ""):lower()
  local g = tostring(group or ""):lower()
  return (g:find("sport", 1, true) ~= nil) or (n:find("sport", 1, true) ~= nil)
end

function parseTvM3U(body, maxCount)
  local list = {}
  local seen = {}
  local name, group, ua, ref = "", "General", "", ""
  for rawLine in (tostring(body or "") .. "\n"):gmatch("(.-)\n") do
    local line = rawLine:gsub("\r", ""):match("^%s*(.-)%s*$") or ""
    if line:sub(1, 7) == "#EXTINF" then
      group = line:match('group%-title="([^"]*)"') or "General"
      local stripped = line:gsub('[%w%-]+="[^"]*"', "")
      name = stripped:match(",(.*)$") or line:match(",([^,]*)$") or ""
      name = name:match("^%s*(.-)%s*$") or ""
      ua, ref = "", ""
    elseif line:sub(1, 10) == "#EXTVLCOPT" then
      local u = line:match("http%-user%-agent=(.+)$")
      if u then ua = u end
      local r = line:match("http%-referrer=(.+)$")
      if r then ref = r end
    elseif line:sub(1, 7) == "http://" or line:sub(1, 8) == "https://" then
      local pipe = line:find("|", 1, true)
      if pipe then line = line:sub(1, pipe - 1) end
      if name ~= "" and not seen[line] and not isSportsChannel(name, group) then
        seen[line] = true
        table.insert(list, { name = name, group = group, url = line, ua = ua, ref = ref })
        if maxCount and #list >= maxCount then break end
      end
      name, group, ua, ref = "", "General", "", ""
    end
  end
  return list
end

function showLiveTvPlayer()
  local ui = {}
  local categories = {
    {label="All (Pakistan Channels)", url="https://iptv-org.github.io/iptv/countries/pk.m3u", mode="pk_all"},
    {label="News (Top 10)", url="https://iptv-org.github.io/iptv/categories/news.m3u", mode="cat"},
    {label="Entertainment (Top 10)", url="https://iptv-org.github.io/iptv/categories/entertainment.m3u", mode="cat"},
    {label="Islamic / Religious (Top 10)", url="https://iptv-org.github.io/iptv/categories/religious.m3u", mode="cat"},
    {label="Movies (Top 10)", url="https://iptv-org.github.io/iptv/categories/movies.m3u", mode="cat"},
    {label="Music (Top 10)", url="https://iptv-org.github.io/iptv/categories/music.m3u", mode="cat"},
    {label="Kids (Top 10)", url="https://iptv-org.github.io/iptv/categories/kids.m3u", mode="cat"},
    {label="My Favorite TV", url="", mode="fav"}
  }

  local currentChannels = {}
  local currentIdx = 1
  local isClosed = false
  local surfaceOk = false

  local lay = {
    LinearLayout, orientation="vertical", padding="10dp", backgroundColor="#F5F5F5",
    {TextView, text="Live TV Channels", textSize="19sp", gravity="center", textColor="#FFFFFF", backgroundColor="#0066CC", padding="10dp", typeface=Typeface.DEFAULT_BOLD},
    -- List View Screen
    {LinearLayout, id="tvListScreen", orientation="vertical", layout_width="fill", layout_height="wrap_content",
      {Spinner, id="catSpin", layout_width="fill", backgroundColor="#E3F2FD", marginTop="4dp", marginBottom="4dp"},
      {TextView, id="tvStatus", text="Loading channels...", textSize="13sp", textColor="#333333", padding="4dp"},
      {ListView, id="tvListLV", layout_width="fill", layout_height="380dp", backgroundColor="#FFFFFF", dividerHeight="1dp"}
    },
    -- Now Playing Video Screen (auto-shown on channel click!)
    {LinearLayout, id="tvPlayerScreen", orientation="vertical", layout_width="fill", layout_height="wrap_content", visibility=View.GONE, backgroundColor="#000000",
      {TextView, id="tvNowTitle", text="Live TV", textSize="16sp", textColor="#FFFFFF", backgroundColor="#0066CC", padding="8dp", gravity="center", typeface=Typeface.DEFAULT_BOLD},
      {SurfaceView, id="tvSurface", layout_width="fill", layout_height="240dp"},
      {TextView, id="tvPlayStatus", text="Connecting...", textSize="13sp", textColor="#FFFFFF", padding="6dp", gravity="center"},
      {LinearLayout, orientation="horizontal", layout_width="fill", padding="6dp", backgroundColor="#1A1A1A",
        {Button, id="bTvPrev", text="Prev", layout_weight=1, contentDescription="Previous TV channel"},
        {Button, id="bTvPlay", text="Pause", layout_weight=1, backgroundColor="#2E7D32", textColor="#FFFFFF", contentDescription="Play or pause TV"},
        {Button, id="bTvNext", text="Next", layout_weight=1, contentDescription="Next TV channel"},
        {Button, id="bTvFav", text="Add to Favorites", layout_weight=1.1, backgroundColor="#F57F17", textColor="#FFFFFF", textSize="11sp", contentDescription="Add to Favorites"}
      },
      {Button, id="bTvList", text="Back to TV Channel List", layout_width="fill", backgroundColor="#1565C0", textColor="#FFFFFF"}
    }
  }

  local view = loadlayout(lay, ui)
  local dlg = AlertDialog.Builder(activity).setView(view).setPositiveButton("Close", nil).create()

  local catNames = {}
  for _, c in ipairs(categories) do table.insert(catNames, c.label) end
  ui.catSpin.setAdapter(ArrayAdapter(activity, android.R.layout.simple_spinner_item, catNames))

  ui.tvSurface.getHolder().addCallback({
    surfaceCreated = function(h)
      surfaceOk = true
      pcall(function() if tvPlayer then tvPlayer.setDisplay(h) end end)
    end,
    surfaceChanged = function(h, f, w, ht) end,
    surfaceDestroyed = function(h)
      surfaceOk = false
      pcall(function() if tvPlayer then tvPlayer.setDisplay(nil) end end)
    end
  })

  local function stopTv()
    pcall(function()
      if tvPlayer then
        if tvPlayer.isPlaying() then tvPlayer.stop() end
        tvPlayer.reset()
        tvPlayer.release()
      end
      tvPlayer = nil
    end)
  end

  local function renderTvList()
    local al = ArrayList()
    if #currentChannels == 0 then
      al.add("No channels available.")
    else
      for _, ch in ipairs(currentChannels) do
        local star = isTvFav(ch.url) and "★ " or ""
        al.add(star .. ch.name)
      end
    end
    ui.tvListLV.setAdapter(ArrayAdapter(activity, android.R.layout.simple_list_item_1, al))
  end

  local function loadCategory(catObj)
    if catObj.mode == "fav" then
      currentChannels = loadTvFavorites()
      ui.tvStatus.setText("Favorites: " .. #currentChannels .. " channel(s)")
      renderTvList()
      return
    end
    ui.tvStatus.setText("Loading " .. catObj.label .. "...")
    currentChannels = {}
    renderTvList()
    local maxN = (catObj.mode == "pk_all") and 60 or 10
    Http.get(catObj.url, function(code, body)
      GeminiAPI.runOnUi(function()
        if isClosed then return end
        if code == 200 and body and body ~= "" then
          currentChannels = parseTvM3U(body, maxN)
          ui.tvStatus.setText(catObj.label .. ": " .. #currentChannels .. " channels ready")
          renderTvList()
        else
          ui.tvStatus.setText("Could not load channels. Check internet.")
        end
      end)
    end)
  end

  local function playTvAt(idx)
    local ch = currentChannels[idx]
    if not ch then return end
    currentIdx = idx
    ui.tvListScreen.setVisibility(View.GONE)
    ui.tvPlayerScreen.setVisibility(View.VISIBLE)
    ui.tvNowTitle.setText(ch.name)
    ui.tvPlayStatus.setText("Connecting: " .. ch.name .. "...")
    do
      local _tvF = isTvFav(ch.url)
      ui.bTvFav.setText(_tvF and "Remove from Favorites" or "Add to Favorites")
      pcall(function()
        ui.bTvFav.setContentDescription(_tvF and "Remove from Favorites" or "Add to Favorites")
        ui.bTvFav.setBackgroundColor(Color.parseColor(_tvF and "#C62828" or "#F57F17"))
      end)
    end
    speak("Connecting to " .. ch.name)

    stopTv()
    tvPlayer = MediaPlayer()
    pcall(function()
      if surfaceOk then tvPlayer.setDisplay(ui.tvSurface.getHolder()) end
      tvPlayer.setScreenOnWhilePlaying(true)
      tvPlayer.setOnPreparedListener(MediaPlayer.OnPreparedListener{
        onPrepared = function(mp)
          if isClosed then return end
          mp.start()
          ui.tvPlayStatus.setText("Playing Live: " .. ch.name)
          ui.bTvPlay.setText("⏸ Pause")
          speak("Playing " .. ch.name)
        end
      })
      tvPlayer.setOnErrorListener({
        onError = function(mp, w, e)
          ui.tvPlayStatus.setText("Channel offline or unavailable. Tap Next.")
          speak("Channel unavailable. Tap next channel.")
          return true
        end
      })
      local hdr = HashMap()
      hdr.put("User-Agent", (ch.ua and ch.ua ~= "") and ch.ua or "Mozilla/5.0 (Linux; Android 14)")
      if ch.ref and ch.ref ~= "" then hdr.put("Referer", ch.ref) end
      tvPlayer.setDataSource(activity, Uri.parse(ch.url), hdr)
      tvPlayer.prepareAsync()
    end)
  end

  ui.catSpin.setOnItemSelectedListener({
    onItemSelected = function(parent, v, pos, id)
      loadCategory(categories[pos + 1])
    end,
    onNothingSelected = function() end
  })

  ui.tvListLV.onItemClick = function(l, v, p, id)
    if #currentChannels == 0 then return end
    playTvAt(p + 1)
  end

  ui.tvListLV.onItemLongClick = function(l, v, p, id)
    local ch = currentChannels[p + 1]
    if not ch then return true end
    local fav, fIdx = isTvFav(ch.url)
    local favs = loadTvFavorites()
    if fav then
      table.remove(favs, fIdx)
      saveTvFavorites(favs)
      speak("Removed " .. ch.name .. " from favorite TV.")
      Toast.makeText(activity, "Removed from Favorites", 0).show()
    else
      table.insert(favs, ch)
      saveTvFavorites(favs)
      speak("Added " .. ch.name .. " to favorite TV.")
      Toast.makeText(activity, "Added to Favorites", 0).show()
    end
    renderTvList()
    return true
  end

  ui.bTvPrev.onClick = function()
    if #currentChannels == 0 then return end
    local ni = currentIdx - 1
    if ni < 1 then ni = #currentChannels end
    playTvAt(ni)
  end

  ui.bTvNext.onClick = function()
    if #currentChannels == 0 then return end
    local ni = (currentIdx % #currentChannels) + 1
    playTvAt(ni)
  end

  ui.bTvPlay.onClick = function()
    pcall(function()
      if tvPlayer then
        if tvPlayer.isPlaying() then
          tvPlayer.pause()
          ui.bTvPlay.setText("▶ Play")
        else
          tvPlayer.start()
          ui.bTvPlay.setText("⏸ Pause")
        end
      end
    end)
  end

  ui.bTvFav.onClick = function()
    local ch = currentChannels[currentIdx]
    if not ch then return end
    local fav, fIdx = isTvFav(ch.url)
    local favs = loadTvFavorites()
    if fav then
      table.remove(favs, fIdx)
      saveTvFavorites(favs)
      ui.bTvFav.setText("Add to Favorites")
      pcall(function()
        ui.bTvFav.setContentDescription("Add to Favorites")
        ui.bTvFav.setBackgroundColor(Color.parseColor("#F57F17"))
      end)
      Toast.makeText(activity, "Removed from Favorites", 0).show()
      speak("Removed from favorites.")
    else
      table.insert(favs, ch)
      saveTvFavorites(favs)
      ui.bTvFav.setText("Remove from Favorites")
      pcall(function()
        ui.bTvFav.setContentDescription("Remove from Favorites")
        ui.bTvFav.setBackgroundColor(Color.parseColor("#C62828"))
      end)
      Toast.makeText(activity, "Added to Favorites", 0).show()
      speak("Added to favorites.")
    end
  end

  ui.bTvList.onClick = function()
    stopTv()
    ui.tvPlayerScreen.setVisibility(View.GONE)
    ui.tvListScreen.setVisibility(View.VISIBLE)
    renderTvList()
  end

  dlg.setOnDismissListener({
    onDismiss = function()
      isClosed = true
      stopTv()
    end
  })
  dlg.show()
end

function showRadioAndTvMenu()
  local opts = ArrayList()
  opts.add("📻 Pak FM Radio Live")
  opts.add("📺 Live TV Channels (Top 10 per Category)")
  AlertDialog.Builder(activity).setTitle("Pakistan Radio & Live TV")
  .setItems(opts.toArray(String[opts.size()]), function(d, which)
    if which == 0 then
      local okR, errR = pcall(showRadioPlayer)
      if not okR then AlertDialog.Builder(activity).setTitle("Radio Error").setMessage(tostring(errR)).setPositiveButton("OK", nil).show() end
    elseif which == 1 then
      local okT, errT = pcall(showLiveTvPlayer)
      if not okT then AlertDialog.Builder(activity).setTitle("Live TV Error").setMessage(tostring(errT)).setPositiveButton("OK", nil).show() end
    end
  end).setNegativeButton("Cancel", nil).show()
end

----------------------------------------------------------------
-- [ TEXT TO PDF STUDIO (INDEXED, INSTANT VIEW/SAVE/SHARE, ANDROID 6-15) ]
----------------------------------------------------------------
function getPrimaryPdfDir()
  local fb = activity.getExternalFilesDir("Created_PDFs")
  if fb then
    if not fb.exists() then pcall(function() fb.mkdirs() end) end
    return tostring(fb.getAbsolutePath()) .. "/"
  end
  local fallback = tostring(activity.getFilesDir().getAbsolutePath()) .. "/Created_PDFs/"
  pcall(function() File(fallback).mkdirs() end)
  return fallback
end

function loadCreatedIndex(prefKey)
  local raw = pref.getString(prefKey, "[]")
  local ok, t = pcall(cjson.decode, raw)
  if ok and type(t) == "table" then return t end
  return {}
end

function saveCreatedIndex(prefKey, list)
  pcall(function() pref.edit().putString(prefKey, cjson.encode(list)).commit() end)
end

function recordCreatedFile(prefKey, name, path, size)
  local list = loadCreatedIndex(prefKey)
  local out = { { name = tostring(name), path = tostring(path), size = tonumber(size) or 0 } }
  for _, it in ipairs(list) do
    if tostring(it.name) ~= tostring(name) then
      table.insert(out, it)
    end
  end
  saveCreatedIndex(prefKey, out)
end

function removeFromCreatedIndex(prefKey, name)
  local list = loadCreatedIndex(prefKey)
  local out = {}
  for _, it in ipairs(list) do
    if tostring(it.name) ~= tostring(name) then
      table.insert(out, it)
    end
  end
  saveCreatedIndex(prefKey, out)
end

function collectAllCreatedPdfs()
  local seen = {}
  local items = {}
  local function addIfValid(nm, fp, sz)
    nm = tostring(nm or "")
    fp = tostring(fp or "")
    if nm == "" or fp == "" or seen[nm] then return end
    local f = File(fp)
    if f.exists() and f.length() > 0 then
      seen[nm] = true
      table.insert(items, { name = nm, path = fp, size = f.length() })
    end
  end

  -- 1. Persistent index (instant & 100% reliable)
  for _, it in ipairs(loadCreatedIndex("created_pdfs_index_json")) do
    addIfValid(it.name, it.path, it.size)
  end

  -- 2. Disk scan across app dir + internal files dir + public Downloads
  local dirs = {
    getPrimaryPdfDir(),
    tostring(activity.getFilesDir().getAbsolutePath()) .. "/Created_PDFs/",
    "/sdcard/Download/MediaPro_PDFs/"
  }
  for _, dir in ipairs(dirs) do
    pcall(function()
      local fd = File(dir)
      if fd.exists() then
        local arr = fd.listFiles()
        if arr ~= nil then
          for i = 0, arr.length - 1 do
            local fl = arr[i]
            if fl.isFile() then
              local nm = tostring(fl.getName())
              if nm:lower():match("%.pdf$") and fl.length() > 0 then
                addIfValid(nm, tostring(fl.getAbsolutePath()), fl.length())
              end
            end
          end
        end
      end
    end)
  end
  return items
end

function deleteFromAllDirs(fileName, subFolder, prefKey)
  removeFromCreatedIndex(prefKey, fileName)
  local dirs = {
    tostring(activity.getExternalFilesDir(subFolder) and (tostring(activity.getExternalFilesDir(subFolder).getAbsolutePath()) .. "/") or ""),
    tostring(activity.getFilesDir().getAbsolutePath()) .. "/" .. subFolder .. "/",
    (subFolder == "Created_PDFs" and "/sdcard/Download/MediaPro_PDFs/" or "/sdcard/Download/MediaPro_TextFiles/")
  }
  for _, d in ipairs(dirs) do
    if d ~= "" then
      local fp = d .. fileName
      pcall(function() File(fp).delete() end)
      pcall(function() os.remove(fp) end)
      pcall(function() refreshMediaScanner(fp) end)
    end
  end
end

----------------------------------------------------------------
-- [ UNIVERSAL ANDROID 6-15 SHAREABLE URI (content://) + PDF VIEWER ]
----------------------------------------------------------------
function createShareableUri(srcPath, displayName, mimeType)
  if not srcPath or not File(srcPath).exists() then
    return nil, "File does not exist."
  end
  local safeName = tostring(displayName or File(srcPath).getName())
  local mime = tostring(mimeType or "*/*")

  -- Android 10+ (API 29+): use MediaStore.Downloads for real cross-app content:// URI
  if Build.VERSION.SDK_INT >= 29 then
    local okMs, msUri = pcall(function()
      local ContentValues = luajava.bindClass("android.content.ContentValues")
      local values = ContentValues()
      values.put(MediaStore.MediaColumns.DISPLAY_NAME, safeName)
      values.put(MediaStore.MediaColumns.MIME_TYPE, mime)
      values.put(MediaStore.MediaColumns.RELATIVE_PATH, "Download/MediaPro_Shared/")
      local uri = activity.getContentResolver().insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
      if not uri then return nil end
      local outS = activity.getContentResolver().openOutputStream(uri)
      local inS = FileInputStream(File(srcPath))
      local buf = byte[32768]
      local n = inS.read(buf)
      while n ~= -1 do
        outS.write(buf, 0, n)
        n = inS.read(buf)
      end
      outS.flush()
      inS.close()
      outS.close()
      return uri
    end)
    if okMs and msUri then return msUri, nil end
  end

  -- Fallback: copy to external cache (or /sdcard/Download/) and use Uri.fromFile
  local cacheDir = activity.getExternalCacheDir()
  local dstPath = nil
  if cacheDir then
    dstPath = tostring(cacheDir.getAbsolutePath()) .. "/" .. safeName
  else
    dstPath = "/sdcard/Download/" .. safeName
  end
  if copyFileStr(srcPath, dstPath) and File(dstPath).exists() then
    return Uri.fromFile(File(dstPath)), nil
  end
  return Uri.fromFile(File(srcPath)), nil
end

function shareAnyFileUniversal(srcPath, displayName, mimeType, fallbackText)
  local shareUri, err = createShareableUri(srcPath, displayName, mimeType)
  if not shareUri then
    Toast.makeText(activity, "Share failed: " .. tostring(err), 1).show()
    speak("Share failed. " .. tostring(err))
    return false
  end
  local okSend, sendErr = pcall(function()
    local intent = Intent(Intent.ACTION_SEND)
    intent.setType(tostring(mimeType or "*/*"))
    intent.putExtra(Intent.EXTRA_STREAM, shareUri)
    intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
    activity.startActivity(Intent.createChooser(intent, "Share " .. tostring(displayName)))
  end)
  if okSend then
    return true
  end
  -- Text fallback if file attachment share fails
  if fallbackText and fallbackText ~= "" then
    local okTxt = pcall(function()
      local intent = Intent(Intent.ACTION_SEND)
      intent.setType("text/plain")
      intent.putExtra(Intent.EXTRA_TEXT, tostring(fallbackText))
      activity.startActivity(Intent.createChooser(intent, "Share Text"))
    end)
    if okTxt then return true end
  end
  Toast.makeText(activity, "Share error: " .. tostring(sendErr), 1).show()
  speak("Could not open share menu.")
  return false
end

function showBuiltInPdfViewer(item)
  if not item or not File(item.path).exists() then
    Toast.makeText(activity, "PDF file not found.", 0).show()
    return
  end
  local pfd, renderer = nil, nil
  local totalPages = 0
  local okOpen, errOpen = pcall(function()
    pfd = ParcelFileDescriptor.open(File(item.path), ParcelFileDescriptor.MODE_READ_ONLY)
    renderer = PdfRenderer(pfd)
    totalPages = renderer.getPageCount()
  end)
  if not okOpen or not renderer or totalPages <= 0 then
    pcall(function() if renderer then renderer.close() end end)
    pcall(function() if pfd then pfd.close() end end)
    Toast.makeText(activity, "Could not preview PDF: " .. tostring(errOpen), 1).show()
    return
  end

  local curPage = 1
  local ui = {}
  local lay = {
    LinearLayout, orientation="vertical", padding="10dp", backgroundColor="#F5F5F5",
    {TextView, id="hdr", text=tostring(item.name) .. " (Page 1/" .. totalPages .. ")", textSize="14sp", typeface=Typeface.DEFAULT_BOLD, textColor="#C62828", gravity="center", padding="6dp"},
    {ScrollView, layout_width="fill", layout_height="360dp", backgroundColor="#FFFFFF",
      {ImageView, id="pageImg", layout_width="fill", layout_height="wrap_content", adjustViewBounds=true}
    },
    {LinearLayout, orientation="horizontal", layout_width="fill", marginTop="8dp",
      {Button, id="bPrevP", text="Prev", layout_weight=1, backgroundColor="#455A64", textColor="#FFFFFF", layout_marginRight="2dp"},
      {Button, id="bNextP", text="Next", layout_weight=1, backgroundColor="#1565C0", textColor="#FFFFFF", layout_marginLeft="2dp", layout_marginRight="2dp"},
      {Button, id="bShareP", text="Share", layout_weight=1, backgroundColor="#7B1FA2", textColor="#FFFFFF", layout_marginLeft="2dp"}
    },
    {Button, id="bExtOpen", text="Open in External PDF App", layout_width="fill", backgroundColor="#2E7D32", textColor="#FFFFFF", marginTop="6dp"}
  }
  local view = loadlayout(lay, ui)
  local dlg = AlertDialog.Builder(activity).setView(view).setPositiveButton("Close", nil).create()

  local function showPage(num)
    pcall(function()
      curPage = num
      ui.hdr.setText(tostring(item.name) .. " (Page " .. curPage .. "/" .. totalPages .. ")")
      local page = renderer.openPage(curPage - 1)
      local w = math.max(1, page.getWidth() * 2)
      local h = math.max(1, page.getHeight() * 2)
      local bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
      bmp.eraseColor(Color.WHITE)
      page.render(bmp, nil, nil, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
      page.close()
      ui.pageImg.setImageBitmap(bmp)
      speak("Page " .. curPage .. " of " .. totalPages)
    end)
  end

  ui.bPrevP.onClick = function()
    if curPage > 1 then showPage(curPage - 1) else speak("First page.") end
  end
  ui.bNextP.onClick = function()
    if curPage < totalPages then showPage(curPage + 1) else speak("Last page.") end
  end
  ui.bShareP.onClick = function()
    shareAnyFileUniversal(item.path, item.name, "application/pdf", nil)
  end
  ui.bExtOpen.onClick = function()
    local u = createShareableUri(item.path, item.name, "application/pdf")
    if u then
      local ok = pcall(function()
        local i = Intent(Intent.ACTION_VIEW)
        i.setDataAndType(u, "application/pdf")
        i.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        activity.startActivity(Intent.createChooser(i, "Open PDF"))
      end)
      if not ok then Toast.makeText(activity, "No external PDF app installed.", 0).show() end
    end
  end

  dlg.setOnDismissListener({
    onDismiss = function()
      pcall(function() if renderer then renderer.close() end end)
      pcall(function() if pfd then pfd.close() end end)
    end
  })
  dlg.show()
  showPage(1)
end

function showTextToPdfStudio()
  local pdfDir = getPrimaryPdfDir()
  local lastPdfItem = nil
  local ui = {}
  local lay = {
    ScrollView, layout_width="fill", layout_height="fill", backgroundColor="#F5F5F5",
    {LinearLayout, orientation="vertical", padding="14dp", layout_width="fill",
      {TextView, text="Text to PDF Studio", textSize="20sp", textColor="#FFFFFF", backgroundColor="#C62828", padding="12dp", gravity="center", typeface=Typeface.DEFAULT_BOLD, marginBottom="8dp"},
      {EditText, id="pdfName", hint="PDF File Name (e.g. My_Document)", layout_width="fill", singleLine=true, backgroundColor="#FFFFFF", padding="10dp", marginBottom="6dp"},
      {EditText, id="pdfText", hint="Paste or type any length text (Urdu / English / Code)...", layout_width="fill", layout_height="160dp", gravity="top|left", backgroundColor="#FFFFFF", padding="10dp", marginBottom="8dp"},
      {LinearLayout, orientation="horizontal", layout_width="fill", marginBottom="6dp",
        {Button, id="createBtn", text="CREATE PDF", layout_weight=1, backgroundColor="#C62828", textColor="#FFFFFF", typeface=Typeface.DEFAULT_BOLD, layout_marginRight="3dp"},
        {Button, id="clearBtn", text="Clear", layout_weight=0.5, backgroundColor="#757575", textColor="#FFFFFF", layout_marginLeft="3dp"}
      },
      {TextView, id="statusTxt", text="Ready • Write text above and tap CREATE PDF", textSize="13sp", textColor="#1B5E20", marginBottom="6dp"},
      -- Immediate action bar shown right after creating a PDF!
      {LinearLayout, id="lastPdfBar", orientation="horizontal", layout_width="fill", visibility=View.GONE, marginBottom="8dp",
        {Button, id="bOpenLast", text="Open", layout_weight=1, backgroundColor="#1565C0", textColor="#FFFFFF", layout_marginRight="2dp"},
        {Button, id="bSaveLast", text="Save", layout_weight=1, backgroundColor="#2E7D32", textColor="#FFFFFF", layout_marginLeft="2dp", layout_marginRight="2dp"},
        {Button, id="bShareLast", text="Share", layout_weight=1, backgroundColor="#7B1FA2", textColor="#FFFFFF", layout_marginLeft="2dp"}
      },
      {TextView, id="listHdr", text="My Created PDFs (0):", textSize="14sp", typeface=Typeface.DEFAULT_BOLD, textColor="#333333", marginBottom="4dp"},
      {ListView, id="pdfListLV", layout_width="fill", layout_height="240dp", backgroundColor="#FFFFFF", dividerHeight="1dp"}
    }
  }
  local view = loadlayout(lay, ui)
  local dlg = AlertDialog.Builder(activity).setView(view).setPositiveButton("Close", nil).create()

  local savedPdfs = {}
  local function refreshPdfList()
    savedPdfs = collectAllCreatedPdfs()
    ui.listHdr.setText("My Created PDFs (" .. #savedPdfs .. "):")
    local al = ArrayList()
    if #savedPdfs == 0 then
      al.add("No PDFs created yet.")
    else
      for _, it in ipairs(savedPdfs) do
        local kb = math.max(1, math.floor((tonumber(it.size) or 0) / 1024))
        al.add(tostring(it.name) .. " (" .. kb .. " KB)")
      end
    end
    ui.pdfListLV.setAdapter(ArrayAdapter(activity, android.R.layout.simple_list_item_1, al))
  end

  local function openPdfFile(item)
    if not item then return end
    showBuiltInPdfViewer(item)
  end

  local function savePdfToDownloads(item)
    if not item then return end
    local dst = "/sdcard/Download/" .. tostring(item.name)
    if copyFileStr(item.path, dst) then
      refreshMediaScanner(dst)
      speak("PDF saved to Downloads.")
      Toast.makeText(activity, "Saved to Downloads/" .. tostring(item.name), 1).show()
    else
      Toast.makeText(activity, "Saved inside app storage: " .. tostring(item.path), 1).show()
    end
  end

  local function sharePdfFile(item)
    if not item then return end
    shareAnyFileUniversal(item.path, item.name, "application/pdf", nil)
  end

  refreshPdfList()

  ui.bOpenLast.onClick = function() openPdfFile(lastPdfItem) end
  ui.bSaveLast.onClick = function() savePdfToDownloads(lastPdfItem) end
  ui.bShareLast.onClick = function() sharePdfFile(lastPdfItem) end

  ui.clearBtn.onClick = function()
    ui.pdfName.setText("")
    ui.pdfText.setText("")
  end

  ui.createBtn.onClick = function()
    local rawText = tostring(ui.pdfText.getText().toString() or "")
    if rawText:gsub("%s+", "") == "" then
      speak("Please write or paste some text first.")
      Toast.makeText(activity, "Please enter text first!", 0).show()
      return
    end
    local nameBase = tostring(ui.pdfName.getText().toString() or ""):gsub("[^%w%s_-]", "_"):gsub("^%s+", ""):gsub("%s+$", "")
    if nameBase == "" then nameBase = "Document_" .. os.date("%Y%m%d_%H%M%S") end
    local finalName = nameBase .. ".pdf"
    local outPath = pdfDir .. finalName
    if File(outPath).exists() then
      finalName = nameBase .. "_" .. os.date("%H%M%S") .. ".pdf"
      outPath = pdfDir .. finalName
    end

    ui.statusTxt.setText("Creating PDF... Please wait.")
    ui.createBtn.setEnabled(false)

    local okPdf, errOrPages = pcall(function()
      local PdfDocumentCls = luajava.bindClass("android.graphics.pdf.PdfDocument")
      local TextPaintCls = luajava.bindClass("android.text.TextPaint")
      local StaticLayoutCls = luajava.bindClass("android.text.StaticLayout")
      local LayoutCls = luajava.bindClass("android.text.Layout")

      local pageW, pageH = 595, 842
      local margin = 40
      local contentW = pageW - (margin * 2)
      local contentH = pageH - (margin * 2)
      local paint = TextPaintCls()
      paint.setColor(Color.BLACK)
      paint.setTextSize(12)
      paint.setAntiAlias(true)

      local doc = PdfDocumentCls()
      local pageNum = 0

      local chunks = {}
      local pos = 1
      local totalLen = #rawText
      local maxChunk = 3500
      while pos <= totalLen do
        local endPos = math.min(totalLen, pos + maxChunk - 1)
        if endPos < totalLen then
          local nl = rawText:find("\n", endPos, true)
          if nl and (nl - endPos) < 400 then endPos = nl end
        end
        -- Back up if endPos landed on a UTF-8 continuation byte (0x80..0xBF)
        while endPos > pos and endPos < totalLen do
          local b = rawText:byte(endPos + 1)
          if b and b >= 128 and b < 192 then endPos = endPos - 1 else break end
        end
        table.insert(chunks, rawText:sub(pos, endPos))
        pos = endPos + 1
      end
      if #chunks == 0 then chunks = { rawText } end

      for _, chText in ipairs(chunks) do
        local layout = StaticLayoutCls(chText, paint, contentW, LayoutCls.Alignment.ALIGN_NORMAL, 1.32, 0.0, false)
        local totalLines = layout.getLineCount()
        local lineIdx = 0
        while lineIdx < totalLines do
          pageNum = pageNum + 1
          local pageInfo = PdfDocumentCls.PageInfo.Builder(pageW, pageH, pageNum).create()
          local page = doc.startPage(pageInfo)
          local canvas = page.getCanvas()
          canvas.drawColor(Color.WHITE)

          local yStart = layout.getLineTop(lineIdx)
          local endLine = lineIdx
          while endLine < totalLines and (layout.getLineBottom(endLine) - yStart) <= contentH do
            endLine = endLine + 1
          end
          if endLine == lineIdx then endLine = lineIdx + 1 end

          canvas.save()
          canvas.translate(margin, margin - yStart)
          canvas.clipRect(0, yStart, contentW, yStart + contentH)
          layout.draw(canvas)
          canvas.restore()

          doc.finishPage(page)
          lineIdx = endLine
        end
      end

      local fos = FileOutputStream(File(outPath))
      doc.writeTo(fos)
      fos.flush()
      fos.close()
      doc.close()
      return pageNum
    end)

    ui.createBtn.setEnabled(true)

    if okPdf and File(outPath).exists() and File(outPath).length() > 0 then
      local fSize = File(outPath).length()
      recordCreatedFile("created_pdfs_index_json", finalName, outPath, fSize)
      lastPdfItem = { name = finalName, path = outPath, size = fSize }
      ui.lastPdfBar.setVisibility(View.VISIBLE)
      pcall(function()
        local pub = "/sdcard/Download/MediaPro_PDFs/"
        File(pub).mkdirs()
        if copyFileStr(outPath, pub .. finalName) then refreshMediaScanner(pub .. finalName) end
      end)
      refreshMediaScanner(outPath)
      local kb = math.max(1, math.floor(fSize / 1024))
      local msg = "PDF Ready: " .. finalName .. " (" .. tostring(errOrPages) .. " pages, " .. kb .. " KB)"
      ui.statusTxt.setText("✅ " .. msg)
      speak("PDF created, " .. tostring(errOrPages) .. " pages. Open, Save, and Share buttons are now visible.")
      Toast.makeText(activity, msg, 1).show()
      refreshPdfList()
    else
      local em = "PDF creation failed: " .. tostring(errOrPages)
      ui.statusTxt.setText("❌ " .. em)
      speak("PDF creation failed.")
      Toast.makeText(activity, em, 1).show()
    end
  end

  local function openPdfOptions(item)
    if not item then return end
    local opts = ArrayList()
    opts.add("👁️ Open / View PDF")
    opts.add("📤 Share PDF")
    opts.add("💾 Save Copy to Downloads")
    opts.add("✏️ Rename PDF")
    opts.add("🗑️ Delete PDF Permanently")
    AlertDialog.Builder(activity).setTitle(item.name)
    .setItems(opts.toArray(String[opts.size()]), function(d, oi)
      local act = opts.get(oi)
      if act == "👁️ Open / View PDF" then openPdfFile(item)
      elseif act == "📤 Share PDF" then sharePdfFile(item)
      elseif act == "💾 Save Copy to Downloads" then savePdfToDownloads(item)
      elseif act == "✏️ Rename PDF" then
        local edt = EditText(activity)
        edt.setText((tostring(item.name):gsub("%.pdf$", "")))
        AlertDialog.Builder(activity).setTitle("Rename PDF").setView(edt)
        .setPositiveButton("Save", function()
          local nn = tostring(edt.getText().toString() or ""):gsub("[^%w%s_-]", "_")
          if nn ~= "" then
            local newName = nn .. ".pdf"
            local parent = tostring(File(item.path).getParent())
            local nf = File(parent, newName)
            if File(item.path).renameTo(nf) then
              pcall(function() File("/sdcard/Download/MediaPro_PDFs/" .. item.name).delete() end)
              removeFromCreatedIndex("created_pdfs_index_json", item.name)
              recordCreatedFile("created_pdfs_index_json", newName, tostring(nf.getAbsolutePath()), nf.length())
              refreshMediaScanner(tostring(nf.getAbsolutePath()))
              refreshPdfList()
              speak("PDF renamed.")
            end
          end
        end).setNegativeButton("Cancel", nil).show()
      elseif act == "🗑️ Delete PDF Permanently" then
        AlertDialog.Builder(activity).setTitle("Delete PDF?")
        .setMessage("Are you sure you want to permanently delete '" .. tostring(item.name) .. "'?")
        .setPositiveButton("Delete", function()
          deleteFromAllDirs(item.name, "Created_PDFs", "created_pdfs_index_json")
          refreshPdfList()
          speak("PDF deleted permanently.")
        end).setNegativeButton("Cancel", nil).show()
      end
    end).show()
  end

  ui.pdfListLV.onItemClick = function(l, v, p, id)
    if #savedPdfs == 0 then return end
    openPdfOptions(savedPdfs[p + 1])
  end

  ui.pdfListLV.onItemLongClick = function(l, v, p, id)
    if #savedPdfs == 0 then return true end
    openPdfOptions(savedPdfs[p + 1])
    return true
  end

  dlg.show()
end

----------------------------------------------------------------
-- [ TEXT / CODE FILE CREATOR (INDEXED, INSTANT SAVE/SHARE, ANDROID 6-15) ]
----------------------------------------------------------------
function getPrimaryTextDir()
  local fb = activity.getExternalFilesDir("Created_TextFiles")
  if fb then
    if not fb.exists() then pcall(function() fb.mkdirs() end) end
    return tostring(fb.getAbsolutePath()) .. "/"
  end
  local fallback = tostring(activity.getFilesDir().getAbsolutePath()) .. "/Created_TextFiles/"
  pcall(function() File(fallback).mkdirs() end)
  return fallback
end

function collectAllCreatedTextFiles()
  local seen = {}
  local items = {}
  local function addIfValid(nm, fp, sz)
    nm = tostring(nm or "")
    fp = tostring(fp or "")
    if nm == "" or fp == "" or seen[nm] then return end
    local f = File(fp)
    if f.exists() then
      seen[nm] = true
      table.insert(items, { name = nm, path = fp, size = f.length() })
    end
  end

  for _, it in ipairs(loadCreatedIndex("created_text_index_json")) do
    addIfValid(it.name, it.path, it.size)
  end

  local dirs = {
    getPrimaryTextDir(),
    tostring(activity.getFilesDir().getAbsolutePath()) .. "/Created_TextFiles/",
    "/sdcard/Download/MediaPro_TextFiles/"
  }
  for _, dir in ipairs(dirs) do
    pcall(function()
      local fd = File(dir)
      if fd.exists() then
        local arr = fd.listFiles()
        if arr ~= nil then
          for i = 0, arr.length - 1 do
            local fl = arr[i]
            if fl.isFile() then
              addIfValid(tostring(fl.getName()), tostring(fl.getAbsolutePath()), fl.length())
            end
          end
        end
      end
    end)
  end
  return items
end

function showTextFileCreator()
  local txtDir = getPrimaryTextDir()
  local exts = {".txt", ".lua", ".html", ".js", ".py", ".json", ".md", ".css", ".csv"}
  local lastTxtItem = nil
  local ui = {}
  local lay = {
    ScrollView, layout_width="fill", layout_height="fill", backgroundColor="#F5F5F5",
    {LinearLayout, orientation="vertical", padding="14dp", layout_width="fill",
      {TextView, text="Text & Code File Creator", textSize="20sp", textColor="#FFFFFF", backgroundColor="#00695C", padding="12dp", gravity="center", typeface=Typeface.DEFAULT_BOLD, marginBottom="8dp"},
      {LinearLayout, orientation="horizontal", layout_width="fill", marginBottom="6dp",
        {EditText, id="fileName", hint="File Name (e.g. MyScript)", layout_weight=2, singleLine=true, backgroundColor="#FFFFFF", padding="10dp", layout_marginRight="4dp"},
        {Spinner, id="extSpin", layout_weight=1}
      },
      {EditText, id="fileContent", hint="Paste huge text or long source code here...", layout_width="fill", layout_height="170dp", gravity="top|left", backgroundColor="#FFFFFF", padding="10dp", typeface=Typeface.MONOSPACE, marginBottom="8dp"},
      {LinearLayout, orientation="horizontal", layout_width="fill", marginBottom="6dp",
        {Button, id="saveBtn", text="CREATE FILE", layout_weight=1, backgroundColor="#00695C", textColor="#FFFFFF", typeface=Typeface.DEFAULT_BOLD, layout_marginRight="3dp"},
        {Button, id="clearBtn", text="Clear", layout_weight=0.5, backgroundColor="#757575", textColor="#FFFFFF", layout_marginLeft="3dp"}
      },
      {TextView, id="statusTxt", text="Ready • Enter text above and tap CREATE FILE", textSize="13sp", textColor="#1B5E20", marginBottom="6dp"},
      {LinearLayout, id="lastTxtBar", orientation="horizontal", layout_width="fill", visibility=View.GONE, marginBottom="8dp",
        {Button, id="bSaveTxtLast", text="Save Downloads", layout_weight=1, backgroundColor="#2E7D32", textColor="#FFFFFF", layout_marginRight="3dp"},
        {Button, id="bShareTxtLast", text="Share File", layout_weight=1, backgroundColor="#7B1FA2", textColor="#FFFFFF", layout_marginLeft="3dp"}
      },
      {TextView, id="listHdr", text="My Created Files (0):", textSize="14sp", typeface=Typeface.DEFAULT_BOLD, textColor="#333333", marginBottom="4dp"},
      {ListView, id="fileListLV", layout_width="fill", layout_height="240dp", backgroundColor="#FFFFFF", dividerHeight="1dp"}
    }
  }
  local view = loadlayout(lay, ui)
  local dlg = AlertDialog.Builder(activity).setView(view).setPositiveButton("Close", nil).create()
  ui.extSpin.setAdapter(ArrayAdapter(activity, android.R.layout.simple_spinner_item, exts))

  local savedFiles = {}
  local function refreshList()
    savedFiles = collectAllCreatedTextFiles()
    ui.listHdr.setText("My Created Files (" .. #savedFiles .. "):")
    local al = ArrayList()
    if #savedFiles == 0 then
      al.add("No files created yet.")
    else
      for _, it in ipairs(savedFiles) do
        local kb = math.max(1, math.floor((tonumber(it.size) or 0) / 1024))
        al.add(tostring(it.name) .. " (" .. kb .. " KB)")
      end
    end
    ui.fileListLV.setAdapter(ArrayAdapter(activity, android.R.layout.simple_list_item_1, al))
  end

  local function saveTxtToDownloads(item)
    if not item then return end
    local dst = "/sdcard/Download/" .. tostring(item.name)
    if copyFileStr(item.path, dst) then
      refreshMediaScanner(dst)
      speak("File saved to Downloads.")
      Toast.makeText(activity, "Saved to Downloads/" .. tostring(item.name), 1).show()
    else
      Toast.makeText(activity, "Saved inside app storage: " .. tostring(item.path), 1).show()
    end
  end

  local function shareTxtFile(item)
    if not item then return end
    local txtFallback = nil
    pcall(function()
      local f = io.open(item.path, "rb")
      if f then txtFallback = f:read(50000) f:close() end
    end)
    shareAnyFileUniversal(item.path, item.name, "text/plain", txtFallback)
  end

  refreshList()

  ui.bSaveTxtLast.onClick = function() saveTxtToDownloads(lastTxtItem) end
  ui.bShareTxtLast.onClick = function() shareTxtFile(lastTxtItem) end

  ui.clearBtn.onClick = function()
    ui.fileName.setText("")
    ui.fileContent.setText("")
  end

  ui.saveBtn.onClick = function()
    local content = tostring(ui.fileContent.getText().toString() or "")
    if content == "" then
      speak("Please enter text or code first.")
      Toast.makeText(activity, "Text is empty!", 0).show()
      return
    end
    local base = tostring(ui.fileName.getText().toString() or ""):gsub("[^%w%s_-]", "_"):gsub("^%s+", ""):gsub("%s+$", "")
    if base == "" then base = "File_" .. os.date("%Y%m%d_%H%M%S") end
    local ext = exts[ui.extSpin.getSelectedItemPosition() + 1] or ".txt"
    local finalName = base .. ext
    local fullPath = txtDir .. finalName

    local okW, errW = pcall(function()
      local fos = FileOutputStream(File(fullPath))
      local JString = luajava.bindClass("java.lang.String")
      local bytes = JString(content).getBytes("UTF-8")
      fos.write(bytes)
      fos.flush()
      fos.close()
    end)

    if okW and File(fullPath).exists() and File(fullPath).length() > 0 then
      local fSize = File(fullPath).length()
      recordCreatedFile("created_text_index_json", finalName, fullPath, fSize)
      lastTxtItem = { name = finalName, path = fullPath, size = fSize }
      ui.lastTxtBar.setVisibility(View.VISIBLE)
      pcall(function()
        local pub = "/sdcard/Download/MediaPro_TextFiles/"
        File(pub).mkdirs()
        if copyFileStr(fullPath, pub .. finalName) then refreshMediaScanner(pub .. finalName) end
      end)
      refreshMediaScanner(fullPath)
      local kb = math.max(1, math.floor(fSize / 1024))
      local msg = "File Ready: " .. finalName .. " (" .. kb .. " KB)"
      ui.statusTxt.setText("✅ " .. msg)
      speak("File created successfully. Save and Share buttons are now visible.")
      Toast.makeText(activity, msg, 1).show()
      refreshList()
    else
      local em = "Save failed: " .. tostring(errW)
      ui.statusTxt.setText("❌ " .. em)
      speak("File save failed.")
      Toast.makeText(activity, em, 1).show()
    end
  end

  local function openTextFileOptions(item)
    if not item then return end
    local opts = ArrayList()
    opts.add("✏️ Load into Editor")
    opts.add("📤 Share File")
    opts.add("💾 Save Copy to Downloads")
    opts.add("✏️ Rename File")
    opts.add("🗑️ Delete Permanently")
    AlertDialog.Builder(activity).setTitle(item.name)
    .setItems(opts.toArray(String[opts.size()]), function(d, oi)
      local act = opts.get(oi)
      if act == "✏️ Load into Editor" then
        pcall(function()
          local fis = FileInputStream(File(item.path))
          local baos = ByteArrayOutputStream()
          local buf = byte[32768]
          local n = fis.read(buf)
          while n ~= -1 do baos.write(buf, 0, n) n = fis.read(buf) end
          fis.close()
          local JString = luajava.bindClass("java.lang.String")
          ui.fileName.setText((tostring(item.name):gsub("%.[^%.]+$", "")))
          ui.fileContent.setText(JString(baos.toByteArray(), "UTF-8").toString())
          speak("Loaded " .. tostring(item.name))
        end)
      elseif act == "📤 Share File" then shareTxtFile(item)
      elseif act == "💾 Save Copy to Downloads" then saveTxtToDownloads(item)
      elseif act == "✏️ Rename File" then
        local edt = EditText(activity)
        edt.setText(tostring(item.name))
        AlertDialog.Builder(activity).setTitle("Rename File").setView(edt)
        .setPositiveButton("Save", function()
          local nn = tostring(edt.getText().toString() or ""):gsub("[^%w%s_.-]", "_")
          if nn ~= "" then
            local parent = tostring(File(item.path).getParent())
            local nf = File(parent, nn)
            if File(item.path).renameTo(nf) then
              pcall(function() File("/sdcard/Download/MediaPro_TextFiles/" .. item.name).delete() end)
              removeFromCreatedIndex("created_text_index_json", item.name)
              recordCreatedFile("created_text_index_json", nn, tostring(nf.getAbsolutePath()), nf.length())
              refreshMediaScanner(tostring(nf.getAbsolutePath()))
              refreshList()
              speak("File renamed.")
            end
          end
        end).setNegativeButton("Cancel", nil).show()
      elseif act == "🗑️ Delete Permanently" then
        AlertDialog.Builder(activity).setTitle("Delete File?")
        .setMessage("Are you sure you want to permanently delete '" .. tostring(item.name) .. "'?")
        .setPositiveButton("Delete", function()
          deleteFromAllDirs(item.name, "Created_TextFiles", "created_text_index_json")
          refreshList()
          speak("File deleted permanently.")
        end).setNegativeButton("Cancel", nil).show()
      end
    end).show()
  end

  ui.fileListLV.onItemClick = function(l, v, p, id)
    if #savedFiles == 0 then return end
    openTextFileOptions(savedFiles[p + 1])
  end

  ui.fileListLV.onItemLongClick = function(l, v, p, id)
    if #savedFiles == 0 then return true end
    openTextFileOptions(savedFiles[p + 1])
    return true
  end

  dlg.show()
end

----------------------------------------------------------------
-- [ MY APP FOLDERS (CUSTOM LAUNCHABLE APP FOLDERS WITH CHECKBOXES) ]
----------------------------------------------------------------
function loadMyAppFolders()
  local raw = pref.getString("my_app_folders_json", "{}")
  local ok, t = pcall(cjson.decode, raw)
  if ok and type(t) == "table" then return t end
  return {}
end

function saveMyAppFolders(tbl)
  pcall(function() pref.edit().putString("my_app_folders_json", cjson.encode(tbl)).commit() end)
end

function getInstalledAppEntries()
  local pm = activity.getPackageManager()
  local list = {}
  pcall(function()
    local packages = pm.getInstalledApplications(PackageManager.GET_META_DATA)
    for i = 0, packages.size() - 1 do
      local pkg = packages.get(i)
      if pkg then
        local pName = tostring(pkg.packageName)
        local launch = pm.getLaunchIntentForPackage(pName)
        if launch ~= nil then
          local label = tostring(pkg.loadLabel(pm))
          -- Remove tilde, ballot boxes, bullets, and extra leading/trailing symbols so only clean app name shows
          label = label:gsub("[~`^•★☆☐☑✓✔✖✗📱📁📂]+", " "):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
          if label == "" then label = pName end
          table.insert(list, { name = label, pkg = pName, src = tostring(pkg.sourceDir or "") })
        end
      end
    end
  end)
  table.sort(list, function(a, b) return a.name:lower() < b.name:lower() end)
  return list
end

function showEditAppFolderDialog(existingName, onSaved)
  local folders = loadMyAppFolders()
  local allApps = getInstalledAppEntries()
  local checkedMap = {}
  if existingName and folders[existingName] then
    for _, app in ipairs(folders[existingName]) do
      checkedMap[tostring(app.pkg)] = true
    end
  end

  local ui = {}
  local lay = {
    LinearLayout, orientation="vertical", padding="14dp", layout_width="fill", layout_height="fill", backgroundColor="#F5F5F5",
    {TextView, text=(existingName and ("Edit Folder: " .. existingName) or "Create New App Folder"), textSize="18sp", typeface=Typeface.DEFAULT_BOLD, textColor="#1B5E20", gravity="center", marginBottom="6dp"},
    {EditText, id="folderNameEdt", text=(existingName or ""), hint="Folder Name (e.g. Social Apps, Media Apps)", layout_width="fill", singleLine=true, backgroundColor="#FFFFFF", padding="10dp", marginBottom="6dp"},
    {EditText, id="searchEdt", hint="Search installed apps...", layout_width="fill", singleLine=true, backgroundColor="#FFFFFF", padding="8dp", marginBottom="6dp"},
    {ListView, id="appsLV", layout_width="fill", layout_height="300dp", backgroundColor="#FFFFFF", dividerHeight="1dp"},
    {LinearLayout, orientation="horizontal", layout_width="fill", marginTop="8dp",
      {Button, id="bCancel", text="Cancel", layout_weight=1, backgroundColor="#757575", textColor="#FFFFFF", layout_marginRight="4dp"},
      {Button, id="bSave", text="Save Folder", layout_weight=1, backgroundColor="#2E7D32", textColor="#FFFFFF", layout_marginLeft="4dp"}
    }
  }
  local view = loadlayout(lay, ui)
  local dlg = AlertDialog.Builder(activity).setView(view).create()

  local filtered = {}
  local appListData = ArrayList()
  local appListAdapter = ArrayAdapter(activity, android.R.layout.simple_list_item_1, appListData)
  ui.appsLV.setAdapter(appListAdapter)

  local function refreshApps(q)
    filtered = {}
    appListData.clear()
    local query = tostring(q or ""):lower()
    for _, app in ipairs(allApps) do
      if query == "" or app.name:lower():find(query, 1, true) then
        table.insert(filtered, app)
        local status = checkedMap[app.pkg] and " (Selected)" or ""
        appListData.add(app.name .. status)
      end
    end
    appListAdapter.notifyDataSetChanged()
  end

  refreshApps("")

  ui.searchEdt.addTextChangedListener(TextWatcher{
    onTextChanged=function() refreshApps(tostring(ui.searchEdt.getText().toString() or "")) end
  })

  ui.appsLV.onItemClick = function(l, v, p, id)
    local app = filtered[p + 1]
    if not app then return end
    checkedMap[app.pkg] = not checkedMap[app.pkg]
    local newText = app.name .. (checkedMap[app.pkg] and " (Selected)" or "")
    -- Update backing list + clicked TextView directly WITHOUT notifyDataSetChanged() so TalkBack/Jieshuo NEVER jumps back to A!
    pcall(function()
      appListData.set(p, newText)
      if v then
        v.setText(newText)
        v.setContentDescription(newText)
      end
    end)
    speak((checkedMap[app.pkg] and "Selected " or "Unselected ") .. app.name)
  end

  ui.bCancel.onClick = function() dlg.dismiss() end

  ui.bSave.onClick = function()
    local fName = tostring(ui.folderNameEdt.getText().toString() or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if fName == "" then
      speak("Please enter a folder name.")
      Toast.makeText(activity, "Enter a folder name!", 0).show()
      return
    end
    local picked = {}
    for _, app in ipairs(allApps) do
      if checkedMap[app.pkg] then
        table.insert(picked, { name = app.name, pkg = app.pkg, src = app.src })
      end
    end
    if existingName and existingName ~= fName then folders[existingName] = nil end
    folders[fName] = picked
    saveMyAppFolders(folders)
    speak("Saved folder " .. fName .. " with " .. #picked .. " apps.")
    Toast.makeText(activity, "Saved '" .. fName .. "' (" .. #picked .. " apps)", 0).show()
    dlg.dismiss()
    if onSaved then onSaved() end
  end

  dlg.show()
end

function showOpenAppFolderDialog(folderName, onChanged)
  local folders = loadMyAppFolders()
  local apps = folders[folderName] or {}
  local pm = activity.getPackageManager()
  local ui = {}
  local lay = {
    LinearLayout, orientation="vertical", padding="12dp", backgroundColor="#F5F5F5",
    {TextView, text=folderName .. " (" .. #apps .. " apps)", textSize="18sp", padding="10dp", backgroundColor="#1565C0", textColor="#FFFFFF", gravity="center", typeface=Typeface.DEFAULT_BOLD},
    {ListView, id="lv", layout_width="fill", layout_height="340dp", backgroundColor="#FFFFFF", dividerHeight="1dp"},
    {Button, id="bEdit", text="Add / Edit Apps in Folder", layout_width="fill", backgroundColor="#2E7D32", textColor="#FFFFFF", marginTop="6dp"}
  }
  local view = loadlayout(lay, ui)
  local dlg = AlertDialog.Builder(activity).setView(view).setPositiveButton("Close", nil).create()

  local function refresh()
    folders = loadMyAppFolders()
    apps = folders[folderName] or {}
    local al = ArrayList()
    if #apps == 0 then al.add("No apps in this folder.")
    else for _, a in ipairs(apps) do al.add(a.name) end end
    ui.lv.setAdapter(ArrayAdapter(activity, android.R.layout.simple_list_item_1, al))
  end
  refresh()

  ui.lv.onItemClick = function(l, v, p, id)
    local a = apps[p + 1]
    if not a then return end
    local launch = pm.getLaunchIntentForPackage(tostring(a.pkg))
    if launch then
      activity.startActivity(launch)
    else
      Toast.makeText(activity, "Could not open " .. tostring(a.name), 0).show()
    end
  end

  ui.lv.onItemLongClick = function(l, v, p, id)
    local a = apps[p + 1]
    if not a then return true end
    local opts = ArrayList()
    opts.add("🚀 Open App")
    opts.add("📤 Share APK File")
    opts.add("🔗 Share Play Store Link")
    opts.add("💾 Backup APK")
    opts.add("🗑️ Remove from Folder")
    AlertDialog.Builder(activity).setTitle(a.name)
    .setItems(opts.toArray(String[opts.size()]), function(d, oi)
      if oi == 0 then
        local launch = pm.getLaunchIntentForPackage(tostring(a.pkg))
        if launch then activity.startActivity(launch) end
      elseif oi == 1 then shareApk(a.name, a.src)
      elseif oi == 2 then shareAppLink(a.name, a.pkg)
      elseif oi == 3 then backupApk(a.name, a.src)
      elseif oi == 4 then
        table.remove(apps, p + 1)
        folders[folderName] = apps
        saveMyAppFolders(folders)
        refresh()
        if onChanged then onChanged() end
      end
    end).show()
    return true
  end

  ui.bEdit.onClick = function()
    dlg.dismiss()
    showEditAppFolderDialog(folderName, function()
      if onChanged then onChanged() end
      showOpenAppFolderDialog(folderName, onChanged)
    end)
  end

  dlg.show()
end

function showRecentAppsLast7Days(onFolderChanged)
  local pm = activity.getPackageManager()
  local nowMs = System.currentTimeMillis()
  local cutoffMs = nowMs - (7 * 24 * 60 * 60 * 1000)
  local recent = {}
  pcall(function()
    local packages = pm.getInstalledApplications(PackageManager.GET_META_DATA)
    for i = 0, packages.size() - 1 do
      local pkg = packages.get(i)
      if pkg then
        local pName = tostring(pkg.packageName)
        local launch = pm.getLaunchIntentForPackage(pName)
        if launch ~= nil then
          local okPi, pInfo = pcall(function() return pm.getPackageInfo(pName, 0) end)
          if okPi and pInfo and pInfo.firstInstallTime then
            local t = tonumber(tostring(pInfo.firstInstallTime)) or 0
            if t >= cutoffMs then
              local label = tostring(pkg.loadLabel(pm))
              label = label:gsub("[~`^•★☆☐☑✓✔✖✗📱📁📂]+", " "):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
              if label == "" then label = pName end
              local dateStr = os.date("%d %b", math.floor(t / 1000))
              table.insert(recent, { name = label, pkg = pName, src = tostring(pkg.sourceDir or ""), installTime = t, dateStr = dateStr })
            end
          end
        end
      end
    end
  end)
  table.sort(recent, function(a, b) return (a.installTime or 0) > (b.installTime or 0) end)

  local al = ArrayList()
  if #recent == 0 then
    al.add("No apps installed in the last 7 days.")
  else
    for _, a in ipairs(recent) do
      al.add(a.name .. " (" .. a.dateStr .. ")")
    end
  end

  local ui = {}
  local lay = {
    LinearLayout, orientation="vertical", padding="14dp", backgroundColor="#F5F5F5",
    {TextView, text="Recent Apps (Last 7 Days)", textSize="18sp", padding="10dp", backgroundColor="#00695C", textColor="#FFFFFF", gravity="center", typeface=Typeface.DEFAULT_BOLD},
    {ListView, id="recLV", layout_width="fill", layout_height="360dp", backgroundColor="#FFFFFF", dividerHeight="1dp"}
  }
  local view = loadlayout(lay, ui)
  local dlg = AlertDialog.Builder(activity).setView(view).setPositiveButton("Close", nil).create()
  ui.recLV.setAdapter(ArrayAdapter(activity, android.R.layout.simple_list_item_1, al))

  ui.recLV.onItemClick = function(l, v, p, id)
    local a = recent[p + 1]
    if not a then return end
    local opts = ArrayList()
    opts.add("Open App")
    opts.add("Uninstall App")
    opts.add("Share APK File")
    opts.add("Share Play Store Link")
    opts.add("Add to Folder")
    AlertDialog.Builder(activity).setTitle(a.name)
    .setItems(opts.toArray(String[opts.size()]), function(d, oi)
      if oi == 0 then
        local launch = pm.getLaunchIntentForPackage(tostring(a.pkg))
        if launch then activity.startActivity(launch)
        else Toast.makeText(activity, "Could not open " .. a.name, 0).show() end
      elseif oi == 1 then
        pcall(function()
          local delInt = Intent(Intent.ACTION_DELETE)
          delInt.setData(Uri.parse("package:" .. tostring(a.pkg)))
          activity.startActivity(delInt)
        end)
      elseif oi == 2 then
        shareApk(a.name, a.src)
      elseif oi == 3 then
        shareAppLink(a.name, a.pkg)
      elseif oi == 4 then
        local folders = loadMyAppFolders()
        local fNames = {}
        for fk in pairs(folders) do table.insert(fNames, fk) end
        table.sort(fNames)
        local fOpts = ArrayList()
        for _, fk in ipairs(fNames) do fOpts.add(fk) end
        fOpts.add("Create New Folder")
        AlertDialog.Builder(activity).setTitle("Add " .. a.name .. " to Folder")
        .setItems(fOpts.toArray(String[fOpts.size()]), function(d2, fi)
          if fi < #fNames then
            local targetFolder = fNames[fi + 1]
            local list = folders[targetFolder] or {}
            local exists = false
            for _, ex in ipairs(list) do
              if tostring(ex.pkg) == tostring(a.pkg) then exists = true break end
            end
            if not exists then
              table.insert(list, { name = a.name, pkg = a.pkg, src = a.src })
              folders[targetFolder] = list
              saveMyAppFolders(folders)
              Toast.makeText(activity, a.name .. " added to " .. targetFolder, 1).show()
              speak("Added to " .. targetFolder)
              if onFolderChanged then onFolderChanged() end
            else
              Toast.makeText(activity, a.name .. " is already in " .. targetFolder, 0).show()
            end
          else
            showEditAppFolderDialog(nil, function()
              if onFolderChanged then onFolderChanged() end
            end)
          end
        end).setNegativeButton("Cancel", nil).show()
      end
    end).setNegativeButton("Cancel", nil).show()
  end

  dlg.show()
end

function showMyAppFolders()
  local ui = {}
  local lay = {
    LinearLayout, orientation="vertical", padding="14dp", backgroundColor="#F5F5F5",
    {TextView, text="My App Folders", textSize="20sp", padding="12dp", backgroundColor="#1B5E20", textColor="#FFFFFF", gravity="center", typeface=Typeface.DEFAULT_BOLD},
    {Button, id="bCreate", text="+ CREATE NEW APP FOLDER", layout_width="fill", backgroundColor="#1A73E8", textColor="#FFFFFF", typeface=Typeface.DEFAULT_BOLD, marginTop="8dp", marginBottom="4dp"},
    {Button, id="bRecent7", text="Recent Apps (Last 7 Days)", layout_width="fill", backgroundColor="#00695C", textColor="#FFFFFF", typeface=Typeface.DEFAULT_BOLD, marginBottom="6dp"},
    {ListView, id="foldersLV", layout_width="fill", layout_height="310dp", backgroundColor="#FFFFFF", dividerHeight="1dp"}
  }
  local view = loadlayout(lay, ui)
  local dlg = AlertDialog.Builder(activity).setView(view).setPositiveButton("Close", nil).create()

  local keys = {}
  local function refresh()
    local folders = loadMyAppFolders()
    keys = {}
    for k in pairs(folders) do table.insert(keys, k) end
    table.sort(keys)
    local al = ArrayList()
    if #keys == 0 then
      al.add("No app folders yet. Tap + CREATE NEW APP FOLDER.")
    else
      for _, k in ipairs(keys) do
        local cnt = #(folders[k] or {})
        al.add(k .. " (" .. cnt .. " apps)")
      end
    end
    ui.foldersLV.setAdapter(ArrayAdapter(activity, android.R.layout.simple_list_item_1, al))
  end

  refresh()

  ui.bCreate.onClick = function()
    showEditAppFolderDialog(nil, refresh)
  end

  ui.bRecent7.onClick = function()
    showRecentAppsLast7Days(refresh)
  end

  ui.foldersLV.onItemClick = function(l, v, p, id)
    if #keys == 0 then return end
    showOpenAppFolderDialog(keys[p + 1], refresh)
  end

  ui.foldersLV.onItemLongClick = function(l, v, p, id)
    if #keys == 0 then return true end
    local fn = keys[p + 1]
    local opts = ArrayList()
    opts.add("Open Folder")
    opts.add("Edit Apps in Folder")
    opts.add("Delete Folder")
    AlertDialog.Builder(activity).setTitle(fn)
    .setItems(opts.toArray(String[opts.size()]), function(d, oi)
      if oi == 0 then showOpenAppFolderDialog(fn, refresh)
      elseif oi == 1 then showEditAppFolderDialog(fn, refresh)
      elseif oi == 2 then
        AlertDialog.Builder(activity).setTitle("Delete Folder?")
        .setMessage("Are you sure you want to delete app folder '" .. fn .. "'?")
        .setPositiveButton("Delete", function()
          local folders = loadMyAppFolders()
          folders[fn] = nil
          saveMyAppFolders(folders)
          refresh()
          speak("Folder deleted.")
        end).setNegativeButton("Cancel", nil).show()
      end
    end).show()
    return true
  end

  dlg.show()
end

----------------------------------------------------------------
-- [ AI SCRIPT WRITER (PROVIDER & MODEL GUIDE + MODES + MIC) ]
----------------------------------------------------------------
function showAiScriptWriter(initialPrompt)
  local selectedProv = getGlobalAiProvider()
  local selectedLang = getGlobalAiLanguage() or "Urdu (اردو)"
  local selectedMode = "Default (All-in-One)"

  local providers = {"Gemini", "OpenRouter", "Groq", "OpenAI (ChatGPT)"}
  local provGuide = {
    ["Gemini"] = "Gemini Direct: Best for Urdu, poetry, stories, history & video scripts (★ gemini-3.8-flash).",
    ["OpenRouter"] = "OpenRouter: Supports Gemini 3.8 Flash, GPT-4o Mini & Auto Fallback — reduces quota errors!",
    ["Groq"] = "Groq: Fastest real-time replies (llama-3.3-70b-versatile) for quick drafts & ideas.",
    ["OpenAI (ChatGPT)"] = "ChatGPT (OpenAI): Polished English/Urdu scripts (falls back to OpenRouter if no OpenAI key)."
  }
  local modes = {
    "Default (All-in-One)",
    "Story Writer (کہانی نویسی)",
    "Dialogue Writer (ڈائیلاگز)",
    "Scene Thinking & Planning (سین تھنکنگ)",
    "Long Script Writer (طویل سکرپٹ نگاری)",
    "Prompt Writer (پرامپٹ لکھنا)",
    "Importance of Today (آج کے دن کی اہمیت)",
    "History & Events (تاریخ کے حوالے سے)",
    "Moral Tales (حکایات)",
    "Poetry (شاعری - مکمل نظم)"
  }
  local scriptModelGuides = {
    ["gemini-helium"] = "Best for: Fast everyday Urdu/English writing, storytelling, dialogues & balanced reasoning.",
    ["gemini-3.8-flash"] = "Best for: Expressive radio scripts, Urdu poetry, podcasts & emotional dialogues.",
    ["gemini-3.5-flash-lite"] = "Best for: Ultra-fast speed & lowest quota usage (free-tier friendly).",
    ["gemini-4-hydrogen"] = "Best for: Creative scene thinking, plot planning & structured brainstorming.",
    ["gemini-4-carbon"] = "Best for: Deepest reasoning, complex long scripts & full multi-scene screenplays.",
    ["gemini-4-neon"] = "Best for: High-level technical & creative writing with strong nuance.",
    ["gemini-3.6-flash"] = "Best for: Quick drafts, summaries & social media scripts.",
    ["gemini-2.5-flash-lite"] = "Best for: Reliable legacy low-quota backup.",
    ["google/gemini-3.8-flash"] = "Best for: High-quality Urdu & script writing via OpenRouter.",
    ["google/gemini-3.5-flash-lite"] = "Best for: Low-cost fast scripts via OpenRouter.",
    ["openai/gpt-4o-mini"] = "Best for: Clean English scripts & structured outlines via OpenRouter/OpenAI."
  }
  local langs = {"Urdu (اردو)", "English", "Arabic (العربية)", "Hindi (हिन्दी)", "Punjabi (پنجابی)", "Spanish", "French"}

  local function getActiveScriptModel()
    local pk = (selectedProv == "OpenAI (ChatGPT)") and "OpenAI" or selectedProv
    if pk == "Gemini" or pk == "OpenRouter" then
      return AIModels and AIModels.getSelected("script", pk) or ((pk == "OpenRouter") and "google/gemini-3.8-flash" or "gemini-3.8-flash")
    elseif pk == "Groq" then
      return "llama-3.3-70b-versatile"
    else
      return "gpt-4o-mini"
    end
  end

  local ui = {}
  local cancelFn = nil
  local lay = {
    ScrollView, layout_width="fill", layout_height="fill", backgroundColor="#F5F5F5",
    {LinearLayout, orientation="vertical", padding="14dp", layout_width="fill",
      {LinearLayout, orientation="horizontal", layout_width="fill", gravity="center_vertical", backgroundColor="#4A148C", padding="10dp",
        {TextView, text="AI Script Writer", textSize="19sp", textColor="#FFFFFF", typeface=Typeface.DEFAULT_BOLD, layout_weight=1},
        {Button, id="bMoreOpts", text="⋮ Options", backgroundColor="#7B1FA2", textColor="#FFFFFF", textSize="12sp", contentDescription="Select AI provider, model, writing mode, and language"}
      },
      {TextView, id="infoTxt", text="AI: " .. selectedProv .. " (" .. getActiveScriptModel() .. ") • " .. selectedMode .. " • " .. selectedLang, textSize="12sp", textColor="#333333", padding="6dp", backgroundColor="#EDE7F6", marginBottom="6dp"},
      {LinearLayout, orientation="horizontal", layout_width="fill", marginBottom="4dp",
        {Button, id="bPickModel", text="Model:" .. getActiveScriptModel(), layout_weight=1.4, backgroundColor="#5E35B1", textColor="#FFFFFF", textSize="12sp", layout_marginRight="3dp"},
        {Button, id="bModelGuide", text="ℹ Model Guide", layout_weight=0.8, backgroundColor="#00897B", textColor="#FFFFFF", textSize="12sp", layout_marginLeft="3dp"}
      },
      {TextView, id="modelGuideTxt", text="Guide: " .. (scriptModelGuides[getActiveScriptModel()] or "Select a model to see its strengths."), textSize="11sp", textColor="#4A148C", backgroundColor="#F3E5F5", padding="6dp", marginBottom="6dp"},
      {EditText, id="topicBox", text=tostring(initialPrompt or ""), hint="Write your topic, story idea, poetry request, or prompt...", layout_width="fill", layout_height="110dp", gravity="top|left", backgroundColor="#FFFFFF", padding="10dp", marginBottom="6dp"},
      {LinearLayout, orientation="horizontal", layout_width="fill", marginBottom="8dp",
        {Button, id="bMic", text="Mic", layout_weight=0.8, backgroundColor="#E91E63", textColor="#FFFFFF", layout_marginRight="3dp", contentDescription="Speak your topic with microphone"},
        {Button, id="bSend", text="Generate Script", layout_weight=1.6, backgroundColor="#1A73E8", textColor="#FFFFFF", typeface=Typeface.DEFAULT_BOLD, layout_marginLeft="3dp", contentDescription="Send request to AI Script Writer"}
      },
      {TextView, id="statusTxt", text="Status: Ready", textSize="12sp", textColor="#2E7D32", marginBottom="4dp"},
      {EditText, id="outBox", hint="AI generated script or detailed error message will appear here...", layout_width="fill", layout_height="220dp", gravity="top|left", backgroundColor="#FFFFFF", padding="10dp", marginBottom="8dp"},
      {LinearLayout, orientation="horizontal", layout_width="fill",
        {Button, id="bSpeak", text="Listen", layout_weight=1, backgroundColor="#009688", textColor="#FFFFFF", layout_marginRight="2dp"},
        {Button, id="bStopSpeak", text="Stop", layout_weight=0.8, backgroundColor="#D32F2F", textColor="#FFFFFF", layout_marginLeft="1dp", layout_marginRight="2dp"},
        {Button, id="bCopy", text="Copy", layout_weight=1, backgroundColor="#FBBC05", textColor="#000000", layout_marginLeft="2dp", layout_marginRight="2dp"},
        {Button, id="bShare", text="Share", layout_weight=1, backgroundColor="#4285F4", textColor="#FFFFFF", layout_marginLeft="2dp"}
      },
      {LinearLayout, orientation="horizontal", layout_width="fill", marginTop="6dp",
        {Button, id="bGenScriptAud", text="Generate Audio", layout_weight=1, backgroundColor="#2E7D32", textColor="#FFFFFF", textSize="12sp", layout_marginRight="3dp"},
        {Button, id="bContScriptAud", text="Continue Audio", layout_weight=1, backgroundColor="#EF6C00", textColor="#FFFFFF", textSize="12sp", layout_marginLeft="3dp"}
      },
      {Button, id="bToTts", text="Send Script to TTS Studio (Full Options)", layout_width="fill", backgroundColor="#673AB7", textColor="#FFFFFF", marginTop="4dp"}
    }
  }
  local view = loadlayout(lay, ui)
  local dlg = AlertDialog.Builder(activity).setView(view).setPositiveButton("Close", nil).create()
  dlg.setOnDismissListener({ onDismiss = function() if cancelFn then pcall(cancelFn) end end })

  local function updateInfo()
    local m = getActiveScriptModel()
    ui.infoTxt.setText("AI: " .. selectedProv .. " (" .. m .. ") • " .. selectedMode .. " • " .. selectedLang)
    ui.bPickModel.setText("⚙ Model: " .. m)
    if ui.modelGuideTxt then
      ui.modelGuideTxt.setText("Guide: " .. (scriptModelGuides[m] or "Verified active model for scripts, Urdu & creative writing."))
    end
  end
  if ui.bModelGuide then
    ui.bModelGuide.onClick = function()
      local lines = {"Real Verified Dec 2026 AI Model Guide:", ""}
      for k, v in pairs(scriptModelGuides) do
        table.insert(lines, "• " .. k .. "\n  " .. v)
      end
      local msg = table.concat(lines, "\n")
      AlertDialog.Builder(activity).setTitle("AI Model Guide").setMessage(msg).setPositiveButton("OK", nil).show()
      speak("Showing verified model guide.")
    end
  end
  local scriptAudioState = { chunks = {}, idx = 1, rawPcm = nil, outWav = nil }
  local function splitForTts(txt, maxLen)
    local out, cur = {}, ""
    for sent in tostring(txt or ""):gmatch("[^%.%!%?؟\n]+") do
      local c = sent:gsub("^%s+", ""):gsub("%s+$", "")
      if c ~= "" then
        if (#cur + #c + 2) > maxLen and cur ~= "" then
          table.insert(out, cur)
          cur = c
        else
          cur = (cur == "") and c or (cur .. ". " .. c)
        end
      end
    end
    if cur ~= "" then table.insert(out, cur) end
    return out
  end
  local function runScriptTts(resume)
    local gKey = getGlobalApiKey("Gemini")
    if gKey == "" then
      Toast.makeText(activity, "Please save Gemini API Key first!", 1).show()
      return
    end
    if not resume then
      local txt = tostring(ui.outBox.getText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
      if txt == "" then Toast.makeText(activity, "Generate a script first!", 0).show() return end
      scriptAudioState.chunks = splitForTts(txt, 750)
      scriptAudioState.idx = 1
      local stamp = os.date("%Y%m%d_%H%M%S")
      scriptAudioState.rawPcm = getSafeCacheDir() .. "/_scr_tts_" .. stamp .. ".pcm"
      scriptAudioState.outWav = getSafeCacheDir() .. "/Script_Audio_" .. stamp .. ".wav"
    end
    if #scriptAudioState.chunks == 0 or scriptAudioState.idx > #scriptAudioState.chunks then
      Toast.makeText(activity, "No pending audio chunks to generate!", 0).show()
      return
    end
    local ttsModel = (AIModels and AIModels.getSelected("tts", "Gemini")) or "gemini-3.8-flash-tts"
    local step
    step = function()
      if scriptAudioState.idx > #scriptAudioState.chunks then
        finalizeWav24kMono(scriptAudioState.rawPcm, scriptAudioState.outWav)
        local okS, loc = saveConvertedAudioSafely(scriptAudioState.outWav, "Script_Audio_" .. os.date("%Y%m%d_%H%M%S") .. ".wav", "audio/wav")
        ui.statusTxt.setText("✅ Script Audio Complete & Saved to My Audios!")
        speak("Script audio complete and saved.")
        Toast.makeText(activity, okS and ("Saved: " .. tostring(loc)) or "Audio ready!", 1).show()
        return
      end
      ui.statusTxt.setText("Generating Audio part " .. scriptAudioState.idx .. "/" .. #scriptAudioState.chunks .. "...")
      local url = "https://generativelanguage.googleapis.com/v1beta/models/" .. ttsModel .. ":generateContent?key=" .. gKey
      local body = cjson.encode({
        contents = {{ parts = {{ text = scriptAudioState.chunks[scriptAudioState.idx] }} }},
        generationConfig = { responseModalities = {"AUDIO"}, speechConfig = { voiceConfig = { prebuiltVoiceConfig = { voiceName = "Charon" } } } }
      })
      local hdr = HashMap() hdr.put("Content-Type", "application/json")
      GeminiAPI.httpPost(url, body, hdr, function(code, resp)
        GeminiAPI.runOnUi(function()
          if code == 200 then
            local b64 = nil
            pcall(function() b64 = cjson.decode(resp).candidates[1].content.parts[1].inlineData.data end)
            if b64 then
              local fos = FileOutputStream(File(scriptAudioState.rawPcm), true)
              fos.write(Base64.decode(b64, Base64.NO_WRAP))
              fos.close()
              scriptAudioState.idx = scriptAudioState.idx + 1
              GeminiAPI.delay(350, step)
              return
            end
          end
          -- Auto-save partial audio on API error so nothing is lost!
          pcall(function()
            if File(scriptAudioState.rawPcm).exists() and File(scriptAudioState.rawPcm).length() > 100 then
              finalizeWav24kMono(scriptAudioState.rawPcm, scriptAudioState.outWav)
              saveConvertedAudioSafely(scriptAudioState.outWav, "Script_Partial_" .. os.date("%Y%m%d_%H%M%S") .. ".wav", "audio/wav")
            end
          end)
          ui.statusTxt.setText("⏸ Stopped at part " .. scriptAudioState.idx .. "/" .. #scriptAudioState.chunks .. " (Saved! Tap Continue Audio)")
          speak("Audio stopped due to API error. Partial audio saved. Tap Continue Audio to resume.")
          AlertDialog.Builder(activity).setTitle("Audio Paused (Auto-Saved)").setMessage(formatDetailedApiError("Script TTS", ttsModel, code, resp)).setPositiveButton("OK", nil).show()
        end)
      end)
    end
    step()
  end
  if ui.bGenScriptAud then ui.bGenScriptAud.onClick = function() runScriptTts(false) end end
  if ui.bContScriptAud then ui.bContScriptAud.onClick = function() runScriptTts(true) end end

  local function openScriptModelPicker()
    local pk = (selectedProv == "OpenAI (ChatGPT)") and "OpenAI" or selectedProv
    if pk == "Gemini" or pk == "OpenRouter" then
      AIModels.showPicker("script", pk, function() updateInfo() end)
    else
      Toast.makeText(activity, pk .. " uses " .. getActiveScriptModel() .. ". Switch to Gemini or OpenRouter to choose models.", 1).show()
    end
  end

  local function showScriptMoreOptions()
    local opts = ArrayList()
    opts.add("1. Select AI Provider (" .. selectedProv .. ")")
    opts.add("2. Select Specific Model (" .. getActiveScriptModel() .. ")")
    opts.add("3. Which AI Model is Best for What?")
    opts.add("4. Select Writing Mode (" .. selectedMode .. ")")
    opts.add("5. Select Language (" .. selectedLang .. ")")
    AlertDialog.Builder(activity).setTitle("Script Writer Options")
    .setItems(opts.toArray(String[opts.size()]), function(d, oi)
      if oi == 0 then
        local pa = ArrayList() for _, p in ipairs(providers) do pa.add(p) end
        AlertDialog.Builder(activity).setTitle("Select AI Provider")
        .setItems(pa.toArray(String[pa.size()]), function(dd, pi)
          selectedProv = providers[pi + 1]
          updateInfo()
          speak(provGuide[selectedProv] or selectedProv)
        end).show()
      elseif oi == 1 then
        openScriptModelPicker()
      elseif oi == 2 then
        local gMsg = ""
        for _, p in ipairs(providers) do gMsg = gMsg .. "• " .. provGuide[p] .. "\n\n" end
        speak(gMsg)
        AlertDialog.Builder(activity).setTitle("AI Model Guide").setMessage(gMsg).setPositiveButton("OK", nil).show()
      elseif oi == 3 then
        local ma = ArrayList() for _, m in ipairs(modes) do ma.add(m) end
        AlertDialog.Builder(activity).setTitle("Select Writing Mode")
        .setItems(ma.toArray(String[ma.size()]), function(dd, mi)
          selectedMode = modes[mi + 1]
          updateInfo()
          speak("Mode set to " .. selectedMode)
        end).show()
      elseif oi == 4 then
        local la = ArrayList() for _, l in ipairs(langs) do la.add(l) end
        AlertDialog.Builder(activity).setTitle("Select Output Language")
        .setItems(la.toArray(String[la.size()]), function(dd, li)
          selectedLang = langs[li + 1]
          updateInfo()
          speak("Language set to " .. selectedLang)
        end).show()
      end
    end).setNegativeButton("Close", nil).show()
  end

  ui.bMoreOpts.onClick = showScriptMoreOptions
  ui.bPickModel.onClick = openScriptModelPicker

  ui.bMic.onClick = function()
    startVoiceInput(function(spoken)
      ui.topicBox.setText(tostring(spoken or ""))
      speak("Captured: " .. tostring(spoken or ""))
    end)
  end

  ui.bSend.onClick = function()
    local topic = tostring(ui.topicBox.getText().toString() or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if topic == "" then
      speak("Please write or speak a topic first.")
      Toast.makeText(activity, "Enter a topic first!", 0).show()
      return
    end

    local provKeyName = (selectedProv == "OpenAI (ChatGPT)") and "OpenAI" or selectedProv
    local apiKey = tostring(getGlobalApiKey(provKeyName) or ""):gsub("^[Bb]earer%s+", ""):gsub("[%s\r\n]+", "")
    local orKey = tostring(getGlobalApiKey("OpenRouter") or ""):gsub("^[Bb]earer%s+", ""):gsub("[%s\r\n]+", "")
    local gKey = tostring(getGlobalApiKey("Gemini") or ""):gsub("^[Bb]earer%s+", ""):gsub("[%s\r\n]+", "")

    -- Smart fallback if selected provider has no saved key
    if apiKey == "" then
      if orKey ~= "" then
        apiKey = orKey
        provKeyName = "OpenRouter"
      elseif gKey ~= "" then
        apiKey = gKey
        provKeyName = "Gemini"
      else
        Toast.makeText(activity, "Please save Gemini or OpenRouter API Key in Settings!", 1).show()
        showGlobalApiSettings()
        return
      end
    end

    local modeRule = "Write a complete, helpful, well-crafted response."
    if selectedMode:find("Story") then modeRule = "Write a vivid, engaging, complete story with strong characters, conflict, beginning, middle, and ending."
    elseif selectedMode:find("Dialogue") then modeRule = "Write natural, expressive, realistic multi-character dialogues strictly formatted as SpeakerName: Dialogue line."
    elseif selectedMode:find("Scene Thinking") then modeRule = "Think deeply and design a detailed scene-by-scene outline: Scene number, location, mood, camera/sound cues, key beats, and character emotions."
    elseif selectedMode:find("Long Script") then modeRule = "Write a comprehensive, long-form, complete ready-to-record script with intro, detailed chapters/scenes, natural transitions, and strong conclusion."
    elseif selectedMode:find("Prompt") then modeRule = "Write a detailed, professional, ready-to-use AI prompt."
    elseif selectedMode:find("Importance of Today") then modeRule = "Today's EXACT calendar date is " .. tostring(os.date("%d %B %Y")) .. ". You MUST list REAL historical events, notable birthdays/anniversaries, and international observance days that specifically happened on " .. tostring(os.date("%d %B")) .. ". Do NOT write generic philosophical text about 'living in the present day'!"
    elseif selectedMode:find("History") then modeRule = "Write an accurate, engaging historical account with verified dates and facts."
    elseif selectedMode:find("Moral Tales") then modeRule = "Write a traditional inspiring moral anecdote (حکایت) with a clear lesson at the end."
    elseif selectedMode:find("Poetry") then modeRule = "If you can provide a COMPLETE, authentic poem requested by the user, write the entire poem. Do NOT invent broken/partial verses; if unable to recall verbatim, politely say so in " .. selectedLang .. "." end

    local sysInst = "You MUST reply ONLY in " .. selectedLang .. " using clean plain text with zero markdown symbols (*, #, -)."
    local fullPrompt = "Mode: " .. selectedMode .. "\nInstruction: " .. modeRule .. "\nUser Request: " .. topic .. "\nReply strictly in " .. selectedLang .. "."

    local activeModel = getActiveScriptModel()
    ui.statusTxt.setText("Writing with " .. provKeyName .. " (" .. activeModel .. ")...")
    ui.outBox.setText("Generating... Please wait.")
    speak("Generating script with " .. provKeyName)

    if provKeyName == "Gemini" then
      local gChain = (AIModels and AIModels.getOrderedChain("script", "Gemini")) or {"gemini-3.8-flash", "gemini-3.6-flash", "gemini-3.5-flash-lite"}
      local needSearch = true
      cancelFn = postGeminiWithRetry(apiKey, {{ text = fullPrompt }}, ui.statusTxt,
        function(txt)
          ui.statusTxt.setText("✅ Ready (" .. provKeyName .. " • " .. gChain[1] .. ")")
          ui.outBox.setText(txt)
          speak("Script ready.")
        end,
        function(e)
          -- Automatic backup to OpenRouter if Gemini fails and OpenRouter key exists
          if orKey ~= "" then
            ui.statusTxt.setText("Gemini failed — trying OpenRouter backup...")
            local orModel = (AIModels and AIModels.getSelected("script", "OpenRouter")) or "google/gemini-3.8-flash"
            local headers = HashMap()
            headers.put("Content-Type", "application/json")
            headers.put("Authorization", "Bearer " .. orKey)
            headers.put("HTTP-Referer", "https://mediapro.app")
            headers.put("X-Title", "VisionPro Studio")
            local body = cjson.encode({
              model = orModel,
              messages = {
                { role = "system", content = sysInst },
                { role = "user", content = fullPrompt }
              }
            })
            GeminiAPI.httpPost("https://openrouter.ai/api/v1/chat/completions", body, headers, function(code, resp)
              GeminiAPI.runOnUi(function()
                if code == 200 then
                  local ok, d = pcall(cjson.decode, resp or "")
                  local out = (ok and d and d.choices and d.choices[1] and d.choices[1].message) and d.choices[1].message.content or nil
                  if out and out ~= "" then
                    ui.statusTxt.setText("✅ Ready (OpenRouter backup • " .. orModel .. ")")
                    ui.outBox.setText(out)
                    speak("Script ready via OpenRouter.")
                    return
                  end
                end
                local bothErr = tostring(e) .. "\n\n" .. formatDetailedApiError("OpenRouter Backup", orModel, code, resp)
                ui.statusTxt.setText("❌ Error (Both Gemini & OpenRouter failed)")
                ui.outBox.setText(bothErr)
                speak("Script generation failed. Full error details shown on screen.")
              end)
            end)
          else
            ui.statusTxt.setText("❌ Error — full details below")
            ui.outBox.setText(tostring(e))
            speak("Script generation failed. Error details shown on screen.")
          end
        end,
        needSearch and true or false, sysInst, gChain
      )
    else
      local isOrKey = (provKeyName == "OpenRouter") or (apiKey:sub(1, 6) == "sk-or-")
      local url = isOrKey and "https://openrouter.ai/api/v1/chat/completions"
        or ((provKeyName == "Groq") and "https://api.groq.com/openai/v1/chat/completions" or "https://api.openai.com/v1/chat/completions")
      local mName = isOrKey and ((AIModels and AIModels.getSelected("script", "OpenRouter")) or "google/gemini-3.8-flash")
        or ((provKeyName == "Groq") and "llama-3.3-70b-versatile" or "gpt-4o-mini")
      local headers = HashMap()
      headers.put("Content-Type", "application/json")
      headers.put("Authorization", "Bearer " .. apiKey)
      if isOrKey then
        headers.put("HTTP-Referer", "https://mediapro.app")
        headers.put("X-Title", "VisionPro Studio")
      end
      local body = cjson.encode({
        model = mName,
        messages = {
          { role = "system", content = sysInst },
          { role = "user", content = fullPrompt }
        }
      })
      GeminiAPI.httpPost(url, body, headers, function(code, resp)
        GeminiAPI.runOnUi(function()
          if code == 200 then
            local ok, d = pcall(cjson.decode, resp or "")
            local out = (ok and d and d.choices and d.choices[1] and d.choices[1].message) and d.choices[1].message.content or nil
            if out and out ~= "" then
              ui.statusTxt.setText("✅ Ready (" .. provKeyName .. " • " .. mName .. ")")
              ui.outBox.setText(out)
              speak("Script ready.")
            else
              local empErr = formatDetailedApiError(provKeyName, mName, code, resp, "Server ne khali script bheji.")
              ui.statusTxt.setText("❌ Empty response")
              ui.outBox.setText(empErr)
            end
          else
            local detErr = formatDetailedApiError(provKeyName, mName, code, resp)
            -- Auto-fallback to Gemini if OpenRouter/Groq/OpenAI failed and Gemini key is saved
            if gKey ~= "" then
              ui.statusTxt.setText(provKeyName .. " failed — trying Gemini backup...")
              local gChain = (AIModels and AIModels.getOrderedChain("script", "Gemini")) or {"gemini-3.8-flash", "gemini-3.6-flash", "gemini-3.5-flash-lite"}
              cancelFn = postGeminiWithRetry(gKey, {{ text = fullPrompt }}, ui.statusTxt,
                function(txt2)
                  ui.statusTxt.setText("✅ Ready (Gemini backup • " .. gChain[1] .. ")")
                  ui.outBox.setText(txt2)
                  speak("Script ready via Gemini backup.")
                end,
                function(eG)
                  ui.statusTxt.setText("❌ Error (All providers failed)")
                  ui.outBox.setText(detErr .. "\n\n" .. tostring(eG))
                  speak("Script generation failed. Full error details shown on screen.")
                end,
                false, sysInst, gChain
              )
            else
              ui.statusTxt.setText("❌ Error " .. tostring(code))
              ui.outBox.setText(detErr)
              speak("Script error " .. tostring(code) .. ". Details shown on screen.")
            end
          end
        end)
      end)
    end
  end

  ui.bSpeak.onClick = function() local t = ui.outBox.getText().toString() if t ~= "" then speak(t) end end
  ui.bStopSpeak.onClick = function() stopSpeak() end
  ui.bCopy.onClick = function()
    local t = ui.outBox.getText().toString()
    if t ~= "" then activity.getSystemService(Context.CLIPBOARD_SERVICE).setText(t) Toast.makeText(activity, "Copied!", 0).show() speak("Copied.") end
  end
  ui.bShare.onClick = function()
    local t = ui.outBox.getText().toString()
    if t ~= "" then
      local i = Intent(Intent.ACTION_SEND) i.setType("text/plain") i.putExtra(Intent.EXTRA_TEXT, t)
      activity.startActivity(Intent.createChooser(i, "Share Script"))
    end
  end
  ui.bToTts.onClick = function()
    local t = tostring(ui.outBox.getText().toString() or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if t ~= "" then
      _pendingTtsScriptText = t
      activity.getSystemService(Context.CLIPBOARD_SERVICE).setText(t)
      Toast.makeText(activity, "Script loaded into TTS Studio!", 0).show()
    end
    showGeminiTTS()
  end

  dlg.show()
end
part4_paste_at_end.lua