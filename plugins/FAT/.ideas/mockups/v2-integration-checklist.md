# Stage 3 (GUI) Integration Checklist - FAT v2

**Plugin:** FAT - 808 Bass Processor
**Mockup Version:** v2
**Generated:** 2026-03-20

## Parameter List

| ID | Type | Relay Type | Range | Default |
|----|------|-----------|-------|---------|
| attack | Float | WebSliderRelay | 0.001 – 0.5 s | 0.02 s |
| release | Float | WebSliderRelay | 0.001 – 2.0 s | 0.05 s |
| width | Float | WebSliderRelay | -1.0 – 1.0 | 0.0 |
| distortion | Float | WebSliderRelay | 0.0 – 1.0 | 0.0 |
| sub_boost | Float | WebSliderRelay | 0.0 – 12.0 dB | 0.0 |

**Non-parameter state (NOT APVTS):**
- `wav_path` (String) — saved via getStateInformation / setStateInformation

**Total relays:** 5
**Total attachments:** 5

---

## 1. Copy UI Files

- [ ] Copy `v2-ui.html` to `Source/ui/public/index.html`
  - The FAT logo is base64-embedded in the HTML — no separate image file needed
- [ ] Copy JUCE frontend library to `Source/ui/public/js/juce/index.js`
  - Source: `<JUCE_ROOT>/modules/juce_gui_extra/native/javascript/index.js`
  - This enables `window.__JUCE__` and the relay communication pipeline
- [ ] Create directory structure: `Source/ui/public/js/juce/`

## 2. Update PluginEditor.h

- [ ] Replace content of `Source/PluginEditor.h` using `v2-PluginEditor-TEMPLATE.h` as reference
- [ ] Update class name: `FATAudioProcessorEditor` (verify matches existing class)
- [ ] Update processor type: `FATAudioProcessor` (verify matches existing processor class)
- [ ] Verify member declaration order: **relays → webView → attachments** (critical)
  - 5 relay declarations (lines before webView)
  - webView declaration (line between relays and attachments)
  - 5 attachment declarations (lines after webView)
- [ ] Relay count (5) matches attachment count (5)

## 3. Update PluginEditor.cpp

- [ ] Replace content of `Source/PluginEditor.cpp` using `v2-PluginEditor-TEMPLATE.cpp` as reference
- [ ] Verify initialization order in constructor initializer list matches declaration order:
  1. attackRelay, releaseRelay, widthRelay, distortionRelay, subBoostRelay
  2. webView (with all 5 `.withOptionsFrom()` calls)
  3. attackAttachment, releaseAttachment, widthAttachment, distortionAttachment, subBoostAttachment
- [ ] Verify all 5 relays registered with `.withOptionsFrom()` in webView constructor options
- [ ] Implement the `loadSample` file chooser in `handleWebViewMessage()` (placeholder in template)
- [ ] Implement `sendMessageToWebView()` calls from processor after sample load completes
- [ ] Verify `.withNativeIntegrationEnabled()` present in WebView options

## 4. Update CMakeLists.txt

- [ ] Append content of `v2-CMakeLists-SNIPPET.txt` to `plugins/FAT/CMakeLists.txt`
- [ ] Verify `juce_add_binary_data` block lists both UI files:
  - `Source/ui/public/index.html`
  - `Source/ui/public/js/juce/index.js`
- [ ] Verify `juce::juce_gui_extra` is linked
- [ ] Verify `JUCE_WEB_BROWSER=1` compile definition is present
- [ ] Re-run CMake configure after edit

## 5. Verify BinaryData Symbol Names

- [ ] After first CMake configure, check generated BinaryData.h:
  ```bash
  grep "extern const char\*" build/*/JuceLibraryCode/BinaryData.h
  ```
- [ ] Confirm symbols match what resourceProvider expects:
  - `BinaryData::index_html` / `BinaryData::index_htmlSize`
  - `BinaryData::juce_index_js` / `BinaryData::juce_index_jsSize`
- [ ] If symbol names differ (JUCE mangles filenames), update `resourceProvider()` in PluginEditor.cpp

## 6. Build and Test (Debug)

- [ ] CMake configure succeeds without errors
- [ ] Debug build compiles without warnings
- [ ] Standalone app launches
- [ ] WebView displays UI (not blank/white)
- [ ] All 5 knobs render correctly
- [ ] Right-click on UI opens browser inspect (WebView dev tools)
- [ ] Console (DevTools) shows no JavaScript errors
- [ ] `window.__JUCE__` object is present in console

## 7. Test Parameter Binding

- [ ] Turn each knob — verify APVTS parameter updates in host automation lane
- [ ] Move automation lane — verify knob position updates in UI
- [ ] Save preset — reload preset — verify all 5 knob positions restore
- [ ] Verify attack knob range: 1ms to 500ms (0.001 – 0.5 s)
- [ ] Verify release knob range: 1ms to 2000ms (0.001 – 2.0 s)
- [ ] Verify width knob is bidirectional: center = 0%, left = -100%, right = +100%
- [ ] Verify distortion knob range: 0% to 100%
- [ ] Verify sub_boost knob range: 0.0 dB to 12.0 dB

## 8. Test Load Sample Flow

- [ ] Click LOAD SAMPLE button
- [ ] Native file dialog opens (not a browser dialog)
- [ ] Selecting a WAV file loads it into processor
- [ ] Waveform display updates with loaded sample data
- [ ] Filename appears in UI (LOAD SAMPLE button hides, filename shows)
- [ ] Save and reload plugin — wav_path restores, filename shows in UI

## 9. Build and Test (Release)

- [ ] Release build compiles without warnings or errors
- [ ] Plugin loads in DAW without crash
- [ ] Reload plugin 10 times — no crashes (validates member destruction order)
- [ ] All parameter bindings work in release build
- [ ] No undefined behavior from member order violation

## 10. WebView-Specific Validation

- [ ] No viewport units in CSS (`100vh`, `100vw`, `100dvh`, `100svh` — all prohibited)
  - Production HTML uses `height: 100%` with `html, body { height: 100%; }`
- [ ] `user-select: none` present in CSS (native application feel)
- [ ] Context menu disabled in JavaScript (right-click suppressed)
- [ ] Resource provider returns all files with no 404 errors (check DevTools Network tab)
- [ ] MIME type `application/javascript` returned for `.js` files (check DevTools)

## 11. WAV Path State Persistence

- [ ] Implement in `FATAudioProcessor::getStateInformation()`:
  ```cpp
  auto state = parameters.copyState();
  state.setProperty("wav_path", currentWavPath, nullptr);
  auto xml = state.createXml();
  copyXmlToBinary(*xml, destData);
  ```
- [ ] Implement in `FATAudioProcessor::setStateInformation()`:
  ```cpp
  auto xmlState = getXmlFromBinary(data, sizeInBytes);
  if (xmlState) {
      auto tree = juce::ValueTree::fromXml(*xmlState);
      parameters.replaceState(tree);
      currentWavPath = tree.getProperty("wav_path", "").toString();
      if (currentWavPath.isNotEmpty())
          loadSample(juce::File(currentWavPath));
  }
  ```
- [ ] After restoring sample, notify editor:
  ```cpp
  if (auto* ed = dynamic_cast<FATAudioProcessorEditor*>(getActiveEditor()))
      ed->sendMessageToWebView("{\"type\":\"sampleLoaded\",\"filename\":\"" +
                               juce::File(currentWavPath).getFileName() + "\"}");
  ```
