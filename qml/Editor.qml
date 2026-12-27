import QtQuick
import QtQml.Models
import QtQuick.Controls
import QtQuick.Layouts
import GenryBL

// The mod editor. One preview for everything: the cursor line, a hovered palette command,
// a hovered emotion or background — all go through Engine.previewUrl and THE renderer.
Item {
    id: ed
    property string projectId
    property int startLine: 0                // opened from «Поиск по всем модам»: that line, the word in the find bar
    property string startFind: ""
    signal back()
    signal openOther(string id, int line, string find)
    property string hoverExtra: ""
    property var issues: []
    property var badges: []                  // the options' marks («🔒», «★», «+1», «↪») after their lines
    property string previewSrc: ""
    property var scene: ({})
    readonly property int errors: issues.filter(i => i.level >= 2).length
    readonly property int warnings: issues.filter(i => i.level === 1).length

    Component.onCompleted: {
        code.setText(Engine.loadStory(projectId))
        issues = Engine.lint(code.text)
        badges = Engine.choiceBadges(code.text)
        code.focusEditor()
        if (shotPage.indexOf("editor") === 0) code.gotoLine(shotPage === "editor-top" || shotPage === "editor-top-hover" ? 1 : 13)
        if (shotPage === "editor-top-hover") hoverExtra = "погода снег"
        if (shotPage === "editor-hover") hoverExtra = qsTr("показать un shy pioneer center dissolve")
        const tabs = { "editor-scene": [0, 1], "editor-chars": [1, 1], "editor-bgs": [2, 2], "editor-audio": [3, 0], "editor-rpy": [0, 2] }
        if (tabs[shotPage]) { leftTabs.currentIndex = tabs[shotPage][0]; infoTabs.currentIndex = tabs[shotPage][1] }
        if (shotPage === "editor-big") big.open = true
        // «гардероб мастерской»: shotArg = "tag outfit [dist]" (the wardrobe loads in the background: --late)
        if (shotPage === "editor-wardrobe") {
            leftTabs.currentIndex = 1
            const a = (shotArg || "dv casual").split(" ")
            Qt.callLater(() => { charBrowser.tag = a[0]; charBrowser.wardrobeOpen = true; charBrowser.outfit = a[1] || ""; charBrowser.dist = a[2] || "" })
        }
        if (shotPage === "editor-play") Qt.callLater(ed.play)
        if (shotPage === "editor-18") { leftTabs.currentIndex = 2; Qt.callLater(() => bgBrowser.adult = true) }
        // «поправить лицо»: shotArg = "tag emotion outfit" (the wardrobe loads in the background: --late)
        if (shotPage === "editor-facefix") {
            leftTabs.currentIndex = 1
            const a = (shotArg || "dv smile casual").split(" ")
            facefixShot.args = a
            facefixShot.start()
        }
        // «кино-режим»: shotArg = "line [clicks [pick]]"
        if (shotPage === "editor-cinema" || shotPage === "editor-cinema-history") Qt.callLater(() => {
            const a = (shotArg || "1 0").split(" ").map(Number)
            cinemaView.begin(code.text, a[0] || 1)
            for (let i = 0; i < (a[1] || 0); ++i) { if (cinemaView.stop.kind === "choice") cinemaView.pick(a[2] || 0); else { cinemaView.shown = 999; cinemaView.advance() } }
            cinemaView.shown = 999
            if (shotPage === "editor-cinema-history") cinemaView.openHistory()
        })
        if (shotPage === "editor-dialogue") Qt.callLater(() => { dialogue.openFor(code.text, code.currentLine); dialogue.fillDemo() })
        if (shotPage === "editor-title") Qt.callLater(() => { titleDialog.openFor(code.text); titleDialog.name = "Лето с последствиями"; titleDialog.colorHex = "#b3001b"; titleDialog.size = 44; titleDialog.bold = true })
        if (shotPage === "editor-choice") Qt.callLater(() => { choiceWizard.openFor(code.text, code.currentLine); choiceWizard.fillDemo() })
        // «умный Enter»: «выбор», the options and their answers typed the way a person would
        if (shotPage === "editor-smart-enter") Qt.callLater(() => {
            code.setText(qsTr("@mod_id genry_enter\n\n: start\nфон ext_square_day\nСлавя: Куда пойдём?\n"))
            code.gotoLine(6)
            code.typeLikeAPerson(["выбор", "\n", "На площадь [+1 Славя]", "\n", "Славя: Пошли!", "\n", "\n",
                                  "Остаться здесь", "\n", "Славя: Ну и ладно.", "\n", "\n", "\n", "Славя: Идём дальше."])
        })
        if (shotPage === "editor-line-menu") Qt.callLater(() => { code.gotoLine(13); ed.lineScenes = Engine.sceneNames(code.text); lineMenu.popup(code, code.width - 300, 160) })
        if (shotPage === "editor-choice-sync") Qt.callLater(() => { choiceWizard.openFor(code.text, code.currentLine); choiceWizard.fillDemo(); choiceSyncShot.start() })
        if (shotPage === "editor-choice-timed") Qt.callLater(() => { choiceWizard.openFor(code.text, code.currentLine); choiceWizard.fillDemo(); choiceWizard.setStyle("timed") })
        if (shotPage === "editor-choice-picker") Qt.callLater(() => { choiceWizard.openFor(code.text, code.currentLine); choiceWizard.fillDemo(); choiceWizard.openPickerDemo() })
        if (shotPage === "editor-screenplay") Qt.callLater(() => { screenplay.openFor(code.text, code.currentLine, ""); screenplay.fillDemo(); screenplay.current = Number(shotArg) || 4 })
        if (shotPage === "editor-form") Qt.callLater(() => cmdForm.openNew(shotArg || "show", {}, code.text, code.currentLine))
        if (shotPage === "editor-library") Qt.callLater(() => { libraryBrowser.open(); libraryBrowser.pendingSearch = shotArg })
        if (shotPage === "editor-map") Qt.callLater(() => { mapEditor.openNew(code.text, code.currentLine); mapEditor.toggle("dining_hall"); mapEditor.setField("dining_hall", "chibi", "dv"); mapEditor.hoverId = "beach" })
        if (shotPage === "editor-form-edit") Qt.callLater(() => { code.gotoLine(Number(shotArg) || 14); ed.editLine() })
        if (shotPage === "editor-storymap") Qt.callLater(() => storyMap.openFor(code.text))
        if (shotPage === "editor-lab") Qt.callLater(() => { labDialog.openLab(); labDialog.pick(Number(shotArg) || 0) })
        if (shotPage === "editor-timeline") Qt.callLater(() => { ed.showTimeline = true; code.gotoLine(Number(shotArg) || 14); ed.refreshPreview() })
        if (shotPage === "editor-history") Qt.callLater(() => historyDialog.openFor(projectId, code.text))
        // V2.1.2 «◆ Герой» and the right-click menu with the transitions
        if (shotPage === "editor-keys-test") Qt.callLater(() => ed.keysSelfTest())
        if (shotPage === "editor-glide-test") Qt.callLater(() => ed.glideSelfTest())
        if (shotPage === "editor-hero") Qt.callLater(() => { code.gotoLine(Number(shotArg) || 14); ed.refreshPreview(); infoTabs.currentIndex = 3 })
        if (shotPage === "editor-menu") Qt.callLater(() => { code.gotoLine(Number(shotArg) || 14); ed.refreshPreview(); ed.transitions = Engine.transitionList(); trEs.popup(code, 260, 40) })
        // «живое кино»: shotArg = "line clicks"
        if (shotPage === "editor-live") Qt.callLater(() => {
            const a = (shotArg || "1 2").split(" ").map(Number)
            cinemaView.beginDocked(code.text, a[0] || 1, preview)
            for (let i = 0; i < (a[1] || 0); ++i) { if (cinemaView.stop.kind === "choice") cinemaView.pick(0); else { cinemaView.shown = 999; cinemaView.advance() } }
            cinemaView.shown = 999
        })
        // the doctor: a page of the usual slips
        if (shotPage === "editor-doctor") Qt.callLater(() => {
            code.setText(qsTr("@mod_id genry_doctor\n@mod_name Доктор\n\n: start\nфон ext_square_dai\nпокзать dv smle pioneer center\nСлава: Привет!\nзвук sunny_day\nпереход finsh\n\n: finish\nтекст Конец.\n"))
            ed.issues = Engine.lint(code.text)
            infoTabs.currentIndex = 0
            code.gotoLine(6)
        })
        if (shotPage === "editor-wait-test") Qt.callLater(() => waitCheck.begin())
        if (shotPage === "editor-dialogue-import") Qt.callLater(() => {
            dialogue.openFor(code.text, code.currentLine)
            dialogue.importUrls(shotArg.split("|").map(p => "file:///" + p))
        })
        if (shotPage === "editor-find") Qt.callLater(() => { code.gotoLine(1); code.openFindWith(shotArg || "Славя", false); code.replaceOpen = true })
        if (shotPage === "editor-search") Qt.callLater(() => searchAll.openWith(shotArg || "Славя"))
        if (shotPage === "editor-break") Qt.callLater(() => breakDialog.openFor(code.text))
        if (shotPage === "editor-publish") Qt.callLater(() => { exportDialog.openFor(projectId, code.text); exportDialog.startPublish() })
        if (shotPage === "editor-crash") Qt.callLater(() => Engine.shotCrash(projectId, code.text))
        if (startLine > 0) Qt.callLater(() => { code.gotoLine(startLine); if (startFind) code.openFindWith(startFind, false) })
        Engine.presence("edit", projectId, code.currentLine)
        refreshPreview()
    }

    // --shot editor-wait-test runs the actual buttons and timers in the preview.
    Timer {
        id: waitCheck
        property int step: 0
        property double since: 0
        interval: 25
        repeat: true
        function begin() {
            cinemaView.begin(": start\nтекст Раз{w=0.4}два{w}три\nпереход end\n: end\nтекст Потом\nконецигры", 5)
            if (cinemaView.stop.text !== "Потом") console.error("SPEECH FAIL late start")
            cinemaView.restart()
            start()
        }
        onTriggered: {
            if (step === 0 && cinemaView.held) {
                if (cinemaView.shown !== 3 || cinemaView.startLine !== 1) console.error("SPEECH FAIL first hold")
                since = Date.now()
                ++step
            } else if (step === 1 && cinemaView.held && cinemaView.waitIndex === 2) {
                if (cinemaView.shown !== 6 || Date.now()-since < 350) console.error("SPEECH FAIL second hold")
                cinemaView.advance()
                ++step
            } else if (step === 2 && !cinemaView.typing) {
                stop()
                console.info(cinemaView.shown === 9 && cinemaView.stop.text === "Раздватри" ? "SPEECH PASS" : "SPEECH FAIL text")
            }
        }
    }

    function refreshPreview() {
        previewSrc = Engine.previewUrl(code.text, code.currentLine, hoverExtra)
        scene = Engine.sceneInfo(code.text, code.currentLine)
        preview.boxes = hoverExtra === "" ? Engine.spriteBoxes(code.text, code.currentLine) : []
        heroBoxes = hoverExtra === "" ? preview.boxes : heroBoxes
        if (timeline.visible) timeline.tdata = Engine.sceneTimeline(code.text, code.currentLine)
    }
    // «Таймлайн» under the editor (remembered between runs)
    property bool showTimeline: Engine.setting("timeline", "false") === "true"
    onShowTimelineChanged: { Engine.setSetting("timeline", showTimeline ? "true" : "false"); if (showTimeline) refreshPreview() }
    function insert(cmd) { hoverExtra = ""; code.insertLine(cmd) }

    // ---- V2.1.2 keyframes as in Filmora («ключ») and «Переход ▸» on a right click
    property var heroBoxes: []                 // the characters at the cursor (Engine.spriteBoxes)
    property string heroTag: ""                // the one the «Герой» tab shows
    property bool autoKey: Engine.setting("autoKey", "false") === "true"
    onAutoKeyChanged: Engine.setSetting("autoKey", autoKey ? "true" : "false")
    property real keySeconds: Number(Engine.setting("keySeconds", "0.6")) || 0.6
    onKeySecondsChanged: Engine.setSetting("keySeconds", String(keySeconds))
    property bool previewHud: Engine.previewHud()
    function boxOf(tag) {
        for (const b of preview.boxes) if (b.tag === tag) return b
        return null
    }
    function keyProps(b) { return { x: b.kx, y: b.ky, zoom: b.zoom, rotate: b.rotate, alpha: b.alpha, flip: !!b.flip } }
    // «ключ sl | x 0.30 | …»: x always; the others when they differ from the usual or from the state before
    function keyText(tag, v, base, secs) {
        const f2 = n => (Math.round(n * 100) / 100).toFixed(2)
        const parts = ["x " + f2(v.x)]
        if (Math.abs(v.y) > 0.004 || Math.abs(base.y) > 0.004) parts.push("y " + f2(v.y))
        if (Math.abs(v.zoom - 1) > 0.004 || Math.abs(base.zoom - 1) > 0.004) parts.push("масштаб " + f2(v.zoom))
        if (Math.abs(v.rotate) > 0.05 || Math.abs(base.rotate) > 0.05) parts.push("поворот " + Math.round(v.rotate))
        if (v.alpha < 0.996 || base.alpha < 0.996) parts.push("прозрачность " + f2(v.alpha))
        if (v.flip) parts.push("кувырок")
        else if (base.flip) parts.push("кувырок нет")
        if (secs > 0) parts.push("время " + Math.round(secs * 10) / 10)
        return "ключ " + tag + " | " + parts.join(" | ")
    }
    // the cursor stands on this character's keyframe: it is rewritten; any other line: a new keyframe goes under it.
    // fresh: always a new one (◆). The tag alone: Ren'Py keeps the face it has, a later emotion is not undone.
    function keyFrame(b, change, fresh) {
        if (!b) return
        const n = code.currentLine
        const here = code.lineText(n)
        const m = here.match(/^(\s*)(ключ|keyframe)\s+([^|\s]+)/i)
        const own = !fresh && !!m && m[3] === b.tag
        let base = keyProps(b)
        if (own) {
            base = { x: b.kx, y: 0, zoom: 1, rotate: 0, alpha: 1, flip: false }
            for (const o of Engine.spriteBoxes(code.text, n - 1)) if (o.tag === b.tag) base = keyProps(o)
        }
        const v = Object.assign(keyProps(b), change)
        let secs = autoKey ? keySeconds : 0
        if (own) {
            const t = here.match(/\|\s*(время|сек|time)\s+([0-9.,]+)/i)
            if (t) secs = Number(t[2].replace(",", "."))
        }
        const line = (m && own ? m[1] : lineIndent()) + keyText(b.tag, v, base, secs)
        if (own) code.setLineText(n, line)
        else code.insertAfterLine(n, line)
        heroTag = b.tag
        previewTimer.restart(); lintTimer.restart(); saveTimer.restart()
    }
    // V2.1.2 the UI self-check of the cinema's glide («ключ … время» between two lines); GLIDETEST lines go to the log
    // (run with --late: the frames are drawn on the image threads)
    property var glideSeen: ({ max: -1, frames: 0, ticks: 0 })
    function glideSelfTest() {
        code.setText("@mod_id genry_glide\n: start\nфон ext_square_day\nпоказать sl smile pioneer center\nСлавя: Стою.\n" +
                     "ключ sl | x 0.20 | масштаб 1.3 | время 0.8\nСлавя: Поехала.\n")
        cinemaView.begin(code.text, 1)
        glideProbe.start()
    }
    Timer {
        id: glideProbe
        interval: 50
        repeat: true
        onTriggered: {
            const g = ed.glideSeen
            g.ticks++
            if (g.ticks === 12) cinemaView.advance()                     // after the first line: on to the glide
            g.frames = Math.max(g.frames, cinemaView.animFrames.length)
            g.max = Math.max(g.max, cinemaView.animIndex)
            if (g.ticks < 120 && (g.ticks < 20 || cinemaView.animIndex >= 0 || cinemaView.animFrames.length > 0)) return
            stop()
            const out = []
            const ok = (name, c, d) => out.push((c ? "PASS " : "FAIL ") + name + (c ? "" : " — " + d))
            ok("the «ключ» stop brings its in-between frames", g.frames >= 5, g.frames)
            ok("they play to the last one", g.max === g.frames - 1, g.max + " of " + g.frames)
            ok("then the layer goes, the new frame stays", cinemaView.animIndex === -1 && cinemaView.animFrames.length === 0 &&
               cinemaView.stop.text === "Поехала.", cinemaView.animIndex + " " + cinemaView.stop.text)
            for (const l of out) console.log("GLIDETEST " + l)
            console.log("GLIDETEST DONE " + out.filter(l => l.indexOf("PASS") === 0).length + "/" + out.length)
        }
    }
    // the UI self-check of «ключ» and «Эффект перехода» (shot mode: nothing is saved); KEYTEST lines go to the log
    function keysSelfTest() {
        const wasAuto = autoKey, out = []
        const ok = (name, c, d) => out.push((c ? "PASS " : "FAIL ") + name + (c ? "" : " — " + d))
        code.setText("@mod_id genry_keys\n: start\nфон ext_square_day\nпоказать dv smile pioneer center dissolve\nАлиса: Привет.\nконецигры\n")
        code.gotoLine(4); refreshPreview()
        applyTransition({ id: "flash_red", title: "t" })
        ok("a transition replaces the one at the end of «показать»", code.lineText(4) === "показать dv smile pioneer center flash_red", code.lineText(4))
        code.gotoLine(5)
        applyTransition({ id: "fade2", title: "t" })
        ok("a line that takes none gets «эффект» under it", code.lineText(6) === "эффект fade2", code.lineText(6))
        code.gotoLine(4); refreshPreview()
        autoKey = false
        keyFrame(boxOf("dv"), { x: 0.3 }, false)
        ok("a drag writes a keyframe under the line", code.lineText(5) === "ключ dv | x 0.30" && code.currentLine === 5, code.lineText(5) + " @" + code.currentLine)
        refreshPreview()
        const b2 = boxOf("dv")
        ok("the preview stands where the keyframe put it", !!b2 && Math.abs(b2.kx - 0.3) < 0.001, b2 ? b2.kx : "none")
        keyFrame(b2, { zoom: 1.5 }, false)
        ok("on its own keyframe a change rewrites it", code.lineText(5) === "ключ dv | x 0.30 | масштаб 1.50" && code.lineText(6) === "Алиса: Привет.",
           code.lineText(5) + " / " + code.lineText(6))
        refreshPreview()
        const b3 = boxOf("dv")
        ok("the size follows", !!b3 && Math.abs(b3.zoom - 1.5) < 0.001, b3 ? b3.zoom : "none")
        autoKey = true
        keyFrame(b3, { rotate: 15 }, false)
        ok("◆ on: the keyframe animates", code.lineText(5) === "ключ dv | x 0.30 | масштаб 1.50 | поворот 15 | время " + keySeconds, code.lineText(5))
        refreshPreview()
        keyFrame(boxOf("dv"), {}, true)
        ok("◆ here: a new keyframe even on its own one", code.lineText(6).indexOf("ключ dv | x 0.30") === 0 && code.currentLine === 6, code.lineText(6))
        keyFrame(boxOf("dv"), { y: 0, zoom: 1, rotate: 0, alpha: 1, flip: false }, false)
        ok("«Сбросить» says the old values back", code.lineText(6) === "ключ dv | x 0.30 | масштаб 1.00 | поворот 0 | время " + keySeconds, code.lineText(6))
        const rpy = Engine.compile(code.text)
        ok("motion reuses the visible character and a named ATL transform",
           !rpy.includes("    show dv:") && rpy.includes('renpy.get_attributes("dv")') &&
           rpy.includes("transform genry_keys__genry_move_") &&
           rpy.includes("ease 0.60 xpos 0.30 xanchor 0.5 zoom 1.50 rotate 15.0"), rpy.slice(-500))
        // V2.1.2 the right click «Это текст / Это команда» on a line that opens with a command word
        code.setText("@mod_id genry_keys\n: start\n    Звук шагов приближался.\nмузыка everlasting_summer\n")
        code.gotoLine(3)
        let role = Engine.lineRole(code.lineText(3))
        ok("a sentence with a command word reads as text, the menu offers the command", role.word === "звук" && role.command === false, JSON.stringify(role))
        setLineRole(role.asCommand, false)
        ok("«Это команда» writes the word small, the indent stays", code.lineText(3) === "    звук шагов приближался.", code.lineText(3))
        code.gotoLine(4)
        role = Engine.lineRole(code.lineText(4))
        setLineRole(role.asText, true)
        ok("«Это текст» puts «текст» in front", role.command === true && code.lineText(4) === "текст музыка everlasting_summer", code.lineText(4))
        ok("«текст …» itself offers nothing", !Engine.lineRole("текст Музыка играла").word, JSON.stringify(Engine.lineRole("текст Музыка играла")))
        autoKey = wasAuto
        for (const l of out) console.log("KEYTEST " + l)
        console.log("KEYTEST DONE " + out.filter(l => l.indexOf("PASS") === 0).length + "/" + out.length)
    }
    property var transitions: []
    property var menuHeroes: []
    property var lineRole: ({})
    function openCodeMenu() {
        if (!transitions.length) transitions = Engine.transitionList()
        menuHeroes = Engine.spriteBoxes(code.text, code.currentLine)
        lineRole = Engine.lineRole(code.lineText(code.currentLine))
        codeMenu.popup()
    }
    // V2.1.2 «Музыка - смысл моей жизни.»: the writer says what the line is - text or the command
    function setLineRole(t, asText) {
        code.setLineText(code.currentLine, t)
        previewTimer.restart(); lintTimer.restart(); saveTimer.restart()
        Engine.toast(asText ? qsTr("Строка — текст рассказчика") : qsTr("Строка — команда"), 0)
    }
    // the line takes the transition at its end (the old one goes); a line that takes none: «эффект …» under it
    function applyTransition(t) {
        const n = code.currentLine
        const r = Engine.withTransition(code.lineText(n), t.id)
        if (r) code.setLineText(n, r)
        else code.insertAfterLine(n, lineIndent() + "эффект " + t.id)
        previewTimer.restart(); lintTimer.restart(); saveTimer.restart()
        Engine.toast(qsTr("Эффект перехода: ") + t.title, 0)
    }
    // palette row -> its window: the choice and dialogue masters, or the command's form
    function openCommand(row) {
        hoverExtra = ""
        if (row.special === "choice") choiceWizard.openFor(code.text, code.currentLine)
        else if (row.special === "dialogue") dialogue.openFor(code.text, code.currentLine)
        else if (row.special === "screenplay") screenplay.openFor(code.text, code.currentLine, "")
        else if (row.id === "map") mapEditor.openNew(code.text, code.currentLine)
        else if (!row.hasFields) insert(row.templ)
        else cmdForm.openNew(row.id, row.preset, code.text, code.currentLine)
    }
    // the line under the cursor -> its form, filled with what the line says
    readonly property var lineForm: Engine.parseCommand(code.lineText(code.currentLine))
    readonly property bool inChoice: !!Engine.choiceBlockAt(code.text, code.currentLine).from
    // «Алиса (злая, слева): …» under the cursor -> the commands it stands for
    readonly property string playKind: Engine.screenplayKind(code.lineText(code.currentLine))
    function expandLine() {
        const r = Engine.expandScreenplayLine(code.text, code.currentLine)
        if (!r.lines.length) { Engine.toast(qsTr("Эта строка — не сценарная: разворачивать нечего"), 1); return }
        code.replaceLine(code.currentLine, r.lines.join("\n"))
        const warn = r.notes.filter(n => n.warn)
        Engine.toast(warn.length ? "⚠ " + warn[0].text : qsTr("Развернул в ") + r.lines.length + qsTr(" стр."), warn.length ? 1 : 0)
    }
    function editLine() {
        // a line of a «выбор» block: the whole choice opens in its studio
        if (Engine.choiceBlockAt(code.text, code.currentLine).from) { choiceWizard.openFor(code.text, code.currentLine); return }
        if (playKind !== "" && playKind !== "prose" && !lineForm.id) { expandLine(); return }
        const p = Engine.parseCommand(code.lineText(code.currentLine))
        if (!p.id) { Engine.toast(qsTr("Эту строку в форме не настроить — выбери команду в палитре"), 1); return }
        if (p.id === "map") mapEditor.openEdit(p.values, code.text, code.currentLine)
        else cmdForm.openEdit(p.id, p.values, code.text, code.currentLine)
    }
    // «Починить» (the doctor): one fix the way the lint offers it - through the editor, so Ctrl+Z takes it back
    function fixOne(issue) {
        const n = issue.line
        if (issue.fixMode === 1) code.setLineText(n, issue.fix)
        else if (issue.fixMode === 2) code.insertAfterLine(n, issue.fix)
        else if (issue.fixMode === 3) code.removeLine(n)
        else if (issue.fixMode === 4) {
            const last = code.starts.length
            code.insertAfterLine(last, (code.lineText(last).trim() === "" ? "" : "\n") + issue.fix)
        }
        else if (issue.fixMode === 5) {
            if (n > 1) code.insertAfterLine(n - 1, issue.fix)
            else code.insertLine(issue.fix)
        }
        Sfx.click()
        previewTimer.restart(); lintTimer.restart(); saveTimer.restart()
        if (issue.line > 0 && issue.fixMode !== 4) code.gotoLine(Math.max(1, issue.line))
    }
    function fixAll() {
        const line = code.currentLine
        ed.save()
        Engine.keepVersion(projectId, code.text, "doctor")
        const text = Engine.applyFixes(code.text, ed.issues)
        if (text === code.text) return
        const before = ed.issues.length
        code.setText(text)
        code.gotoLine(Math.min(line, code.starts.length))
        ed.issues = Engine.lint(code.text)
        ed.badges = Engine.choiceBadges(code.text)
        ed.save()
        ed.refreshPreview()
        Engine.toast(qsTr("Доктор починил, что мог: было замечаний ") + before + qsTr(", осталось ") + ed.issues.length +
                     qsTr(". Прежний текст — в «Истории»"), 0)
    }
    function save() { Engine.saveStory(projectId, code.text) }
    function gotoStoryLine(n) { code.gotoLine(n) }
    function play(beginning) { Engine.play(projectId, code.text, beginning ? 1 : code.currentLine) }
    // «кино-режим»: the mod plays in the constructor from the cursor line (above the first scene: from the start)
    function cinema(beginning) { ed.save(); cinemaView.begin(code.text, beginning ? 1 : code.currentLine) }
    function stepLine(dir) {
        const lines = code.text.split("\n")
        let n = code.currentLine
        do { n += dir } while (n >= 1 && n <= lines.length && lines[n - 1].trim() === "")
        code.gotoLine(Math.max(1, Math.min(lines.length, n)))
    }

    Timer { id: previewTimer; interval: 40; onTriggered: ed.refreshPreview() }
    Timer { id: presenceTimer; interval: 2500; onTriggered: Engine.presence(cinemaView.opened ? "cinema" : "edit", ed.projectId, code.currentLine) }
    Timer { id: choiceSyncShot; interval: 900; onTriggered: choiceWizard.demoSync() }
    Timer { id: facefixShot; property var args: []; interval: 9000; onTriggered: charBrowser.fixFace(args[0], args.slice(1).join(" "), "") }
    Timer { id: lintTimer; interval: 300; onTriggered: { ed.issues = Engine.lint(code.text); ed.badges = Engine.choiceBadges(code.text) } }
    Timer { id: saveTimer; interval: 900; onTriggered: ed.save() }
    Timer { id: liveTimer; interval: 450; onTriggered: cinemaView.reload(code.text) }      // «живое кино»: the edit on screen
    onHoverExtraChanged: previewTimer.restart()
    Connections {
        target: code
        function onEdited() { previewTimer.restart(); lintTimer.restart(); saveTimer.restart(); if (cinemaView.opened && cinemaView.docked) liveTimer.restart() }
        function onCurrentLineChanged() { previewTimer.restart(); presenceTimer.restart() }
    }
    Connections {
        target: Engine
        function onAssetsChanged() { previewTimer.restart(); lintTimer.restart() }
        // GenryBL gave the mod a free @mod_id: the editor shows the story as it is on disk, the cursor stays
        function onStoryRewritten(id, text) {
            if (id !== ed.projectId || text === code.text) return
            const line = code.currentLine
            code.setText(text)
            code.gotoLine(line)
        }
    }

    Shortcut { sequences: [StandardKey.Save]; onActivated: { ed.save(); Engine.toast(qsTr("Сохранено"), 0) } }
    Shortcut { sequence: "F5"; onActivated: ed.play() }
    Shortcut { sequence: "Shift+F5"; enabled: !Engine.busy && !cinemaView.opened; onActivated: ed.play(true) }
    Shortcut { sequence: "Shift+F6"; enabled: !cinemaView.opened; onActivated: ed.cinema(true) }
    Shortcut { sequence: "F6"; enabled: !cinemaView.opened; onActivated: ed.cinema() }
    Shortcut { sequence: "Ctrl+D"; enabled: !dialogue.opened; onActivated: dialogue.openFor(code.text, code.currentLine) }
    Shortcut { sequence: "Ctrl+E"; enabled: !cmdForm.opened; onActivated: ed.editLine() }
    Shortcut { sequence: "Ctrl+Shift+E"; enabled: !cmdForm.opened; onActivated: ed.expandLine() }
    Shortcut { sequence: "Ctrl+Shift+V"; enabled: !screenplay.opened; onActivated: screenplay.openFor(code.text, code.currentLine, Engine.clipboardText()) }
    Shortcut { sequence: "Ctrl+K"; onActivated: { leftTabs.currentIndex = 0; palette.focusSearch() } }
    Shortcut { sequence: "Ctrl+M"; enabled: !storyMap.opened; onActivated: storyMap.openFor(code.text) }
    Shortcut { sequence: "Ctrl+T"; onActivated: ed.showTimeline = !ed.showTimeline }
    Shortcut { sequences: [StandardKey.Find]; onActivated: code.openFind(false) }
    Shortcut { sequence: "Ctrl+H"; onActivated: code.openFind(true) }
    Shortcut { sequence: "F3"; onActivated: code.findNext() }
    Shortcut { sequence: "Shift+F3"; onActivated: code.findPrev() }
    Shortcut { sequence: "Ctrl+Shift+F"; enabled: !searchAll.opened; onActivated: { ed.save(); searchAll.openWith(code.selectedText) } }
    Shortcut { sequence: "F7"; enabled: !breakDialog.opened; onActivated: { ed.save(); breakDialog.openFor(code.text) } }
    BreakDialog {
        id: breakDialog
        onGotoLine: (line) => { breakDialog.close(); code.gotoLine(line) }
        onWatch: (route, seed) => { breakDialog.close(); cinemaView.beginRoute(code.text, route, seed) }
        onClosed: code.focusEditor()
    }
    SearchAllDialog {
        id: searchAll
        projectId: ed.projectId
        storyText: code.text
        onOpenAt: (id, line, query, cs) => {
            searchAll.close()
            if (id === ed.projectId) { code.gotoLine(line); code.openFindWith(query, cs) }
            else { ed.save(); ed.openOther(id, line, query) }
        }
        onClosed: code.focusEditor()
    }
    Repeater {                                   // Alt+1..9: the quick inserts of the palette
        model: 9
        Item { required property int index; Shortcut { sequence: "Alt+" + (index + 1); enabled: !cmdForm.opened; onActivated: palette.runPin(index) } }
    }
    CinemaView {
        id: cinemaView
        onGotoLine: (line) => code.gotoLine(line)
        onOpened: Engine.presence("cinema", ed.projectId, code.currentLine)
        onClosed: { code.focusEditor(); Engine.presence("edit", ed.projectId, code.currentLine) }
    }
    // the live cinema re-walks the story when a picture / sound comes into the project too
    Connections { target: Engine; function onAssetsChanged() { if (cinemaView.opened && cinemaView.docked) liveTimer.restart() } }
    CommandForm {
        id: cmdForm
        onAccepted: (line, replace) => {
            if (replace) code.replaceLine(cmdForm.storyLine, line)
            else ed.insert(line)
        }
        onClosed: code.focusEditor()
    }
    LibraryBrowser {
        id: libraryBrowser
        onInsertLine: (cmd) => ed.insert(cmd)
        onClosed: code.focusEditor()
    }
    MapEditor {
        id: mapEditor
        onAccepted: (line, replace) => {
            if (replace) code.replaceLine(mapEditor.storyLine, line)
            else ed.insert(line)
        }
        onClosed: code.focusEditor()
    }
    ScreenplayDialog {
        id: screenplay
        onInsertBlock: (block) => ed.insert(block)
        onClosed: code.focusEditor()
    }
    DialogueDialog {
        id: dialogue
        onInsertBlock: (block) => ed.insert(block)
        onClosed: code.focusEditor()
    }
    // «+» on the current line: what to put right under it
    property var lineScenes: []
    function lineIndent() {
        const t = code.lineText(code.currentLine)
        const ind = t.match(/^\s*/)[0]
        return /^\s*-(?!>)/.test(t) ? ind + "    " : ind            // under an option: its own lines
    }
    function lastSpeaker() {
        const lines = code.text.split("\n")
        for (let i = Math.min(lines.length, code.currentLine) - 1; i >= 0; --i) {
            const m = lines[i].match(/^\s*([^\s\-\[:#@][^:]{0,30}):\s/)
            if (m && m[1].toLowerCase() !== "выбор") return m[1]
        }
        return "Славя"
    }
    function endChoice() {
        // the options are over: close the choice, or put the cursor right after it to go on with the story
        const b = Engine.choiceBlockAt(code.text, code.currentLine)
        if (!b.from) return
        const head = code.lineText(b.from).match(/^\s*/)[0]
        if (/^\s*конецвыбора/i.test(code.lineText(b.to))) code.insertAfterLine(b.to, head)
        else code.insertAfterLine(b.to, head + "конецвыбора")
    }
    Menu {
        id: lineMenu
        MenuItem { text: qsTr("Реплика героя"); onTriggered: code.insertAfterLine(code.currentLine, ed.lineIndent() + ed.lastSpeaker() + ": ") }
        MenuItem { text: qsTr("Слова рассказчика"); onTriggered: code.insertAfterLine(code.currentLine, ed.lineIndent() + "текст ") }
        MenuItem { text: qsTr("Сменить локацию (фон)…"); onTriggered: cmdForm.openNew("bg", {}, code.text, code.currentLine) }
        MenuItem { text: qsTr("Выбор…"); onTriggered: choiceWizard.openFor(code.text, code.currentLine) }
        MenuItem { text: qsTr("Конец выбора — дальше история"); visible: ed.inChoice; height: visible ? implicitHeight : 0; onTriggered: ed.endChoice() }
        Menu {
            id: lineJumpMenu
            title: qsTr("Перейти в сцену")
            Instantiator {
                model: ed.lineScenes
                delegate: MenuItem {
                    required property string modelData
                    text: modelData
                    onTriggered: code.insertAfterLine(code.currentLine, ed.lineIndent() + "переход " + modelData)
                }
                onObjectAdded: (index, object) => lineJumpMenu.insertItem(index, object)
                onObjectRemoved: (index, object) => lineJumpMenu.removeItem(object)
            }
            MenuSeparator {}
            MenuItem { text: qsTr("Другая…"); onTriggered: cmdForm.openNew("jump", {}, code.text, code.currentLine) }
        }
        MenuItem { text: qsTr("Новая сцена…"); onTriggered: cmdForm.openNew("label", {}, code.text, code.currentLine) }
        MenuItem { text: qsTr("Конец игры"); onTriggered: code.insertAfterLine(code.currentLine, ed.lineIndent() + "конецигры") }
    }
    Menu {
        id: codeMenu
        width: 380
        MenuItem {
            visible: !!ed.lineRole.word && ed.lineRole.command
            height: visible ? implicitHeight : 0
            text: qsTr("Это текст, а не команда «%1»").arg(ed.lineRole.word || "")
            onTriggered: ed.setLineRole(ed.lineRole.asText, true)
        }
        MenuItem {
            visible: !!ed.lineRole.word && !ed.lineRole.command
            height: visible ? implicitHeight : 0
            text: qsTr("Это команда «%1», а не текст").arg(ed.lineRole.word || "")
            onTriggered: ed.setLineRole(ed.lineRole.asCommand, false)
        }
        MenuSeparator { visible: !!ed.lineRole.word; height: visible ? implicitHeight : 0 }
        Menu {
            title: qsTr("Пауза в реплике")
            width: 234
            MenuItem { text: qsTr("Полсекунды"); onTriggered: code.insertAtCaret("{w=0.5}") }
            MenuItem { text: qsTr("1 секунда"); onTriggered: code.insertAtCaret("{w=1}") }
            MenuItem { text: qsTr("2 секунды"); onTriggered: code.insertAtCaret("{w=2}") }
            MenuItem { text: qsTr("До щелчка"); onTriggered: code.insertAtCaret("{w}") }
        }
        Menu {
            id: trMenu
            width: 380
            title: qsTr("Эффект перехода")
            Instantiator {
                model: ed.transitions.filter(t => ["dissolve", "dspr", "fade", "fade2", "flash", "none"].indexOf(t.id) >= 0)
                delegate: MenuItem { required property var modelData; text: modelData.title + "   ·   " + modelData.id; onTriggered: ed.applyTransition(modelData) }
                onObjectAdded: (index, object) => trMenu.insertItem(index, object)
                onObjectRemoved: (index, object) => trMenu.removeItem(object)
            }
            MenuSeparator {}
            Menu {
                id: trEs
                width: 380
                title: qsTr("Родные из Лета")
                Instantiator {
                    model: ed.transitions.filter(t => t.g === 0)
                    delegate: MenuItem { required property var modelData; text: modelData.title + "   ·   " + modelData.id; onTriggered: ed.applyTransition(modelData) }
                    onObjectAdded: (index, object) => trEs.insertItem(index, object)
                    onObjectRemoved: (index, object) => trEs.removeItem(object)
                }
            }
            Menu {
                id: trRp
                width: 380
                title: "Ren'Py"
                Instantiator {
                    model: ed.transitions.filter(t => t.g === 1)
                    delegate: MenuItem { required property var modelData; text: modelData.title + "   ·   " + modelData.id; onTriggered: ed.applyTransition(modelData) }
                    onObjectAdded: (index, object) => trRp.insertItem(index, object)
                    onObjectRemoved: (index, object) => trRp.removeItem(object)
                }
            }
            Menu {
                id: trMods
                width: 380
                title: qsTr("Из модов")
                Instantiator {
                    model: ed.transitions.filter(t => t.g === 2)
                    delegate: MenuItem { required property var modelData; text: modelData.title + "   ·   " + modelData.id; onTriggered: ed.applyTransition(modelData) }
                    onObjectAdded: (index, object) => trMods.insertItem(index, object)
                    onObjectRemoved: (index, object) => trMods.removeItem(object)
                }
            }
        }
        Menu {
            id: keyMenu
            width: 380
            title: qsTr("◆ Ключевой кадр")
            enabled: ed.menuHeroes.length > 0
            Instantiator {
                model: ed.menuHeroes
                delegate: MenuItem {
                    required property var modelData
                    text: modelData.image
                    onTriggered: { ed.keyFrame(modelData, {}, true); infoTabs.currentIndex = 3 }
                }
                onObjectAdded: (index, object) => keyMenu.insertItem(index, object)
                onObjectRemoved: (index, object) => keyMenu.removeItem(object)
            }
        }
        Menu {
            title: qsTr("Запуск с начала")
            width: 322
            MenuItem { text: qsTr("Кино с начала     Shift+F6"); onTriggered: ed.cinema(true) }
            MenuItem { text: qsTr("Играть с начала     Shift+F5"); enabled: !Engine.busy; onTriggered: ed.play(true) }
        }
        MenuItem { text: qsTr("Добавить строку…"); onTriggered: { ed.lineScenes = Engine.sceneNames(code.text); lineMenu.popup() } }
        MenuSeparator {}
        MenuItem { text: qsTr("Вырезать"); enabled: code.hasSelection; onTriggered: code.cut() }
        MenuItem { text: qsTr("Копировать"); enabled: code.hasSelection; onTriggered: code.copy() }
        MenuItem { text: qsTr("Вставить из буфера"); onTriggered: code.paste() }
        MenuItem { text: qsTr("Выделить всё"); onTriggered: code.selectAll() }
    }
    ChoiceDialog {
        id: choiceWizard
        onInsertBlock: (block) => ed.insert(block)
        onReplaceBlock: (from, to, block) => code.replaceLines(from, to, block)
        onClosed: code.focusEditor()
    }
    ExportDialog { id: exportDialog; onClosed: code.focusEditor() }
    StoryMap {
        id: storyMap
        onGotoLine: (line) => code.gotoLine(line)
        onCreateScene: (name) => ed.createScene(name)
        onClosed: code.focusEditor()
    }
    // a way leads to a scene that is not there («Создать» on the story map): the scene at the end of the story
    function createScene(name) {
        const n = code.starts.length
        const last = code.lineText(n)
        code.insertAfterLine(n, (last.trim() === "" ? "" : "\n") + ": " + name + "\nтекст ")
        Engine.toast(qsTr("Сцена «") + name + qsTr("» добавлена в конец — пиши"), 0)
    }
    ModFilesDialog { id: modFilesDialog; onClosed: code.focusEditor() }
    LabDialog {
        id: labDialog
        // a piece with scenes of its own goes to the end of the story; a plain one under the cursor
        onInsertPiece: (body, atEnd) => {
            if (!atEnd) { ed.insert(body); return }
            const last = code.starts.length
            code.insertAfterLine(last, (code.lineText(last).trim() === "" ? "" : "\n") + body)
        }
        onWatch: (story) => cinemaView.begin(story, 1)
        onClosed: code.focusEditor()
    }
    HistoryDialog {
        id: historyDialog
        onRestored: (text) => { code.setText(text); ed.issues = Engine.lint(code.text); ed.badges = Engine.choiceBadges(code.text); ed.refreshPreview() }
        onClosed: code.focusEditor()
    }
    ModTitleDialog {
        id: titleDialog
        onApplied: (text) => { code.setText(text); ed.save(); ed.issues = Engine.lint(code.text); ed.refreshPreview(); Engine.toast(qsTr("Название мода обновлено"), 0) }
        onClosed: code.focusEditor()
    }
    Connections {
        target: Engine
        function onEngineCheckFinished(clean, lines) {
            checkDialog.clean = clean
            checkDialog.lines = lines
            checkDialog.open()
        }
    }
    Dialog {
        id: checkDialog
        property bool clean: false
        property var lines: []
        anchors.centerIn: parent
        width: Math.min(ed.width - 80, 1100)
        modal: true
        title: clean ? qsTr("Движок БЛ: мод чистый") : qsTr("Движок БЛ нашёл проблемы")
        standardButtons: Dialog.Ok
        ScrollView {
            implicitHeight: Math.min(480, report.implicitHeight + 10)
            anchors.fill: parent
            TextArea {
                id: report
                readOnly: true
                wrapMode: TextEdit.Wrap
                text: checkDialog.clean ? qsTr("Ren'Py 7.4 (lint самой игры) не нашёл ни одной ошибки в моде.") : checkDialog.lines.join("\n")
                font.family: Theme.mono
                font.pixelSize: 13
            }
        }
    }

    // ---------------------------------------------------------------- top bar
    Rectangle {
        id: top
        width: parent.width
        height: 62
        color: Theme.bg2
        z: 2
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.line }
        // A laptop at 125-150 % Windows scale is ~1280 px wide: the old one-line bar pushed «Играть» off the edge.
        // Now «← Меню», the name, the problems chip, «Экспорт», «Кино» and «Играть» always stay; the tools fold
        // into «☰ Ещё» when they do not fit. The tools keep their width inside a clipping box (never hidden), so
        // the bar always knows how much room they would need.
        readonly property real toolsNeed: tools.implicitWidth + 10
        readonly property real fixedNeed: menuBtn.implicitWidth + Math.min(titleInk.implicitWidth, 420) + nameBtn.implicitWidth + chipBox.width +
                                          exportBtn.implicitWidth + (stopBtn.visible ? stopBtn.implicitWidth + 10 : 0) + cinemaBtn.implicitWidth +
                                          playBtn.implicitWidth + 10 * 8 + 26 + 40
        readonly property bool compact: fixedNeed + toolsNeed > width
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 14
            spacing: 10
            PillButton { id: menuBtn; dark: true; text: qsTr("← Меню"); onClicked: { ed.save(); ed.back() } }
            InkText {
                id: titleInk
                text: Engine.currentProjectName; size: 26; color: Theme.gold; Layout.alignment: Qt.AlignVCenter
                Layout.maximumWidth: top.compact ? 300 : 520
                clip: true
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: titleDialog.openFor(code.text) }
            }
            PillButton {
                id: nameBtn
                dark: true
                text: qsTr("Aa Название")
                onClicked: titleDialog.openFor(code.text)
                ToolTip.visible: hovered
                ToolTip.text: qsTr("Как мод выглядит в списке модов БЛ: свой шрифт, цвет, размер")
            }
            Rectangle {
                id: chipBox
                Layout.alignment: Qt.AlignVCenter
                height: 26; radius: 13
                width: chip.implicitWidth + 22
                color: ed.errors ? "#33ff5566" : ed.warnings ? "#33ffc857" : "#3357c785"
                border.color: ed.errors ? Theme.bad : ed.warnings ? Theme.warn : Theme.good
                Text {
                    id: chip
                    anchors.centerIn: parent
                    text: ed.errors ? qsTr("✖ ошибок: ") + ed.errors + (ed.warnings ? " · ⚠ " + ed.warnings : "")
                                    : ed.warnings ? qsTr("⚠ предупреждений: ") + ed.warnings : qsTr("✓ всё чисто")
                    color: Theme.text; font.family: Theme.ui; font.pixelSize: 13; font.bold: true
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: infoTabs.currentIndex = 0 }
            }
            Item { Layout.fillWidth: true }
            // the tools: in a line when they fit, folded into «☰ Ещё» when they do not
            Item {
                Layout.preferredWidth: top.compact ? 0 : tools.implicitWidth
                Layout.preferredHeight: tools.implicitHeight
                clip: true
                Row {
                    id: tools
                    spacing: 10
                    readonly property bool linePlay: ed.playKind !== "" && ed.playKind !== "prose" && !ed.lineForm.id
                    PillButton {
                        dark: true
                        text: tools.linePlay ? qsTr("⇲ Развернуть строку") : qsTr("✎ Настроить строку")
                        enabled: tools.linePlay || !!ed.lineForm.id || ed.inChoice
                        onClicked: tools.linePlay ? ed.expandLine() : ed.editLine()
                        ToolTip.visible: hovered
                        ToolTip.text: tools.linePlay ? qsTr("Сценарная строка → команды, которые она означает: показать …, фон …, реплика (Ctrl+Shift+E)")
                                                     : qsTr("Открыть строку под курсором в её окне: все параметры, картинки, превью (Ctrl+E)")
                    }
                    PillButton {
                        dark: true
                        text: qsTr("✍ Сценарий")
                        onClicked: screenplay.openFor(code.text, code.currentLine, "")
                        ToolTip.visible: hovered
                        ToolTip.text: qsTr("Пиши как сценарий: вставь сценарий, переписку или главу — станут фонами, спрайтами и репликами (Ctrl+Shift+V — из буфера)")
                    }
                    PillButton {
                        dark: true
                        accent: ed.inChoice
                        text: ed.inChoice ? qsTr("⑂ Этот выбор") : qsTr("⑂ Выбор")
                        onClicked: choiceWizard.openFor(code.text, code.currentLine)
                        ToolTip.visible: hovered
                        ToolTip.text: ed.inChoice ? qsTr("Открыть выбор под курсором в студии: текст, превью, карточка варианта (Ctrl+E)")
                                                  : qsTr("Студия выбора: пишешь варианты текстом, окно помогает — очки, замки, «запомнит», превью меню БЛ")
                    }
                    PillButton {
                        dark: true
                        text: qsTr("♪ Диалог")
                        onClicked: dialogue.openFor(code.text, code.currentLine)
                        ToolTip.visible: hovered
                        ToolTip.text: qsTr("Диалог + озвучка: реплики таблицей, озвучка файлами по порядку, кадр игры сразу (Ctrl+D)")
                    }
                    PillButton {
                        dark: true
                        text: qsTr("Библиотека")
                        onClicked: libraryBrowser.open()
                        ToolTip.visible: hovered
                        ToolTip.text: qsTr("Картинки всех модов из твоей мастерской БЛ: спрайты, фоны, CG — взять в свой мод")
                    }
                    PillButton { dark: true; text: qsTr("Папка мода"); onClicked: Engine.openFolder(Engine.projectDir(ed.projectId)) }
                    PillButton {
                        dark: true
                        text: qsTr("📦 Файлы мода")
                        enabled: !Engine.busy
                        onClicked: modFilesDialog.openFor(ed.projectId, code.text)
                        ToolTip.visible: hovered
                        ToolTip.text: qsTr("Что реально уедет к игрокам: размер по файлам, чего не хватает, что лежит зря")
                    }
                    PillButton {
                        dark: true
                        text: qsTr("🧪 Лаборатория")
                        onClicked: labDialog.openLab()
                        ToolTip.visible: hovered
                        ToolTip.text: qsTr("Готовые куски сцен: скример, гроза, выбор на время, кодовый замок, звонок… — каждый проверен самой игрой")
                    }
                    PillButton {
                        dark: true
                        accent: ed.showTimeline
                        text: qsTr("🎞 Таймлайн")
                        onClicked: ed.showTimeline = !ed.showTimeline
                        ToolTip.visible: hovered
                        ToolTip.text: qsTr("Сцена дорожками, как в видеоредакторе: фон, герои, реплики, музыка, эффекты — тащи клипы, чтобы переставить строки (Ctrl+T)")
                    }
                    PillButton {
                        dark: true
                        text: qsTr("💥 Сломай мой мод")
                        onClicked: { ed.save(); breakDialog.openFor(code.text) }
                        ToolTip.visible: hovered
                        ToolTip.text: qsTr("GenryBL пройдёт мод сотни раз, как разные игроки, и покажет, где он ломается: недостижимые концовки, вечные замки, тупики, петли (F7)")
                    }
                    PillButton {
                        dark: true
                        text: qsTr("🗺 Карта сюжета")
                        onClicked: storyMap.openFor(code.text)
                        ToolTip.visible: hovered
                        ToolTip.text: qsTr("Все сцены и пути между ними: что недостижимо, что ведёт в никуда, где мод обрывается (Ctrl+M)")
                    }
                    PillButton {
                        dark: true
                        text: qsTr("🕘 История")
                        onClicked: { ed.save(); historyDialog.openFor(ed.projectId, code.text) }
                        ToolTip.visible: hovered
                        ToolTip.text: qsTr("История версий: GenryBL сам хранит копии сценария — вернуть любую можно одним кликом")
                    }
                    PillButton {
                        dark: true
                        text: qsTr("Проверить движком")
                        enabled: !Engine.busy
                        onClicked: Engine.engineCheck(ed.projectId, code.text)
                        ToolTip.visible: hovered
                        ToolTip.text: qsTr("Родной lint Ren'Py самой игры: картинки, метки, синтаксис (1-2 минуты)")
                    }
                }
            }
            PillButton {
                visible: top.compact
                dark: true
                text: qsTr("☰ Ещё")
                onClicked: moreMenu.popup()
                Menu {
                    id: moreMenu
                    MenuItem {
                        text: tools.linePlay ? qsTr("Развернуть строку") : qsTr("Настроить строку")
                        enabled: tools.linePlay || !!ed.lineForm.id || ed.inChoice
                        onTriggered: tools.linePlay ? ed.expandLine() : ed.editLine()
                    }
                    MenuItem { text: qsTr("Сценарий — пиши как сценарий"); onTriggered: screenplay.openFor(code.text, code.currentLine, "") }
                    MenuItem { text: qsTr("Выбор и последствия"); onTriggered: choiceWizard.openFor(code.text, code.currentLine) }
                    MenuItem { text: qsTr("Диалог + озвучка"); onTriggered: dialogue.openFor(code.text, code.currentLine) }
                    MenuItem { text: qsTr("Библиотека картинок"); onTriggered: libraryBrowser.open() }
                    MenuSeparator {}
                    MenuItem { text: qsTr("Найти и заменить (Ctrl+F, Ctrl+H)"); onTriggered: code.openFind(true) }
                    MenuItem { text: qsTr("Поиск по всем модам (Ctrl+Shift+F)"); onTriggered: { ed.save(); searchAll.openWith(code.selectedText) } }
                    MenuItem { text: qsTr("Папка мода"); onTriggered: Engine.openFolder(Engine.projectDir(ed.projectId)) }
                    MenuItem { text: qsTr("Лаборатория механик"); onTriggered: labDialog.openLab() }
                    MenuItem { text: qsTr("Таймлайн сцены"); onTriggered: ed.showTimeline = !ed.showTimeline }
                    MenuItem { text: qsTr("Карта сюжета"); onTriggered: storyMap.openFor(code.text) }
                    MenuItem { text: qsTr("Сломай мой мод (F7)"); onTriggered: { ed.save(); breakDialog.openFor(code.text) } }
                    MenuItem { text: qsTr("Файлы мода — что уедет к игрокам"); enabled: !Engine.busy; onTriggered: modFilesDialog.openFor(ed.projectId, code.text) }
                    MenuItem { text: qsTr("История версий"); onTriggered: { ed.save(); historyDialog.openFor(ed.projectId, code.text) } }
                    MenuItem { text: qsTr("Проверить движком игры"); enabled: !Engine.busy; onTriggered: Engine.engineCheck(ed.projectId, code.text) }
                }
            }
            PillButton {
                id: exportBtn
                dark: true
                text: qsTr("⇪ Экспорт")
                enabled: !Engine.busy
                onClicked: exportDialog.openFor(ed.projectId, code.text)
                ToolTip.visible: hovered
                ToolTip.text: qsTr("Отдать мод людям: архив для игроков или папка для Мастерской Steam — после проверки самой игрой")
            }
            PillButton { id: stopBtn; visible: Engine.gameRunning; text: qsTr("■ Стоп"); onClicked: Engine.stopGame() }
            PillButton {
                id: cinemaBtn
                accent: true
                text: qsTr("▶ Кино  F6")
                onClicked: ed.cinema()
                ToolTip.visible: hovered
                ToolTip.text: qsTr("Смотреть с курсора (F6) или с начала истории (Shift+F6)")
            }
            // the big one
            AbstractButton {
                id: playBtn
                implicitWidth: 168
                implicitHeight: 42
                enabled: !Engine.busy
                hoverEnabled: true
                onClicked: { Sfx.play("gui/sfx/select.ogg"); ed.play() }
                scale: pressed ? 0.96 : hovered ? 1.03 : 1
                Behavior on scale { NumberAnimation { duration: 120 } }
                background: Rectangle {
                    radius: 21
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: playBtn.enabled ? "#b5e27a" : Theme.panel3 }
                        GradientStop { position: 1; color: playBtn.enabled ? "#6fa33a" : Theme.panel3 }
                    }
                    border.color: "#ffdd7d"
                    border.width: playBtn.hovered ? 2 : 0
                }
                contentItem: Row {
                    spacing: 8
                    leftPadding: 18
                    Text { text: Engine.busy ? "…" : "▶"; color: "#16240c"; font.pixelSize: 18; anchors.verticalCenter: parent.verticalCenter }
                    Text { text: Engine.gameRunning ? qsTr("Заново") : qsTr("Играть"); color: "#16240c"; font.family: Theme.riffic; font.pixelSize: 20; font.bold: true; anchors.verticalCenter: parent.verticalCenter }
                    Text { text: "F5"; color: "#2e4a16"; font.family: Theme.mono; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
                }
                ToolTip.visible: hovered
                ToolTip.text: qsTr("Открыть в игре сцену под курсором (F5) или весь мод с начала (Shift+F5)")
            }
        }
    }

    // ---------------------------------------------------------------- body
    SplitView {
        anchors.top: top.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: timeline.visible ? timeline.top : parent.bottom
        orientation: Qt.Horizontal
        handle: Rectangle {
            implicitWidth: 5
            color: SplitHandle.pressed || SplitHandle.hovered ? Theme.accent : Theme.line
            Behavior on color { ColorAnimation { duration: 120 } }
        }

        Rectangle {
            SplitView.preferredWidth: 400
            SplitView.minimumWidth: 320
            color: Theme.panel
            TabBar {
                id: leftTabs
                width: parent.width
                background: Rectangle { color: Theme.bg2 }
                DarkTab { text: qsTr("Команды") }
                DarkTab { text: qsTr("Персонажи"); accentColor: "#5fb3ff" }
                DarkTab { text: qsTr("Фоны"); accentColor: "#8be9fd" }
                DarkTab { text: qsTr("Звук"); accentColor: "#50fa7b" }
            }
            StackLayout {
                anchors.top: leftTabs.bottom
                anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                currentIndex: leftTabs.currentIndex
                Palette {
                    id: palette
                    onInsert: (cmd) => ed.insert(cmd)
                    onHoverCommand: (cmd) => ed.hoverExtra = cmd
                    onOpenForm: (row) => ed.openCommand(row)
                    onOpenTab: (index, query) => leftTabs.currentIndex = index
                    onLeave: code.focusEditor()
                }
                CharacterBrowser { id: charBrowser; onInsert: (cmd) => ed.insert(cmd); onHoverCommand: (cmd) => ed.hoverExtra = cmd }
                BackgroundBrowser { id: bgBrowser; onInsert: (cmd) => ed.insert(cmd); onHoverCommand: (cmd) => ed.hoverExtra = cmd }
                AudioBrowser { onInsert: (cmd) => ed.insert(cmd) }
            }
        }

        CodeEditor {
            id: code
            SplitView.fillWidth: true
            SplitView.minimumWidth: 380
            issues: ed.issues
            badges: ed.badges
            lineTool: true
            onLineToolClicked: (line, anchor) => { ed.lineScenes = Engine.sceneNames(code.text); lineMenu.popup(anchor, anchor.width + 4, 0) }
            onContextMenuRequested: ed.openCodeMenu()
            onReplaced: (n) => {
                previewTimer.restart(); lintTimer.restart(); saveTimer.restart()
                Engine.toast(n ? qsTr("Заменено: ") + n + qsTr(" (Ctrl+Z вернёт всё сразу)") : qsTr("Нечего заменять"), n ? 0 : 1)
            }
        }

        Rectangle {
            SplitView.preferredWidth: 620
            SplitView.minimumWidth: 440
            color: Theme.panel
            ColumnLayout {
                anchors.fill: parent
                spacing: 0
                PreviewPane {
                    id: preview
                    Layout.fillWidth: true
                    Layout.preferredHeight: (width - 24) * 9 / 16 + 72
                    source: ed.previewSrc
                    extra: ed.hoverExtra
                    line: code.currentLine
                    lines: code.starts.length
                    onSeek: (n) => code.gotoLine(n)
                    onStep: (d) => ed.stepLine(d)
                    onEnlarge: big.open = true
                    onLiveCinema: { ed.save(); cinemaView.beginDocked(code.text, code.currentLine, preview) }
                    // a character dragged on the frame: its «показать» line takes the new place / distance
                    onMoveSprite: (n, pos, dist) => {
                        code.setLineText(n, Engine.placeSprite(code.lineText(n), pos, dist))
                        previewTimer.restart(); lintTimer.restart(); saveTimer.restart()
                    }
                    // V2.1.2 ◆: the mouse writes keyframes; a click picks the character for «Герой»
                    autoKey: ed.autoKey
                    hud: ed.previewHud
                    onAutoKeyToggled: (on) => ed.autoKey = on
                    onHudToggled: (on) => { Engine.setPreviewHud(on); ed.previewHud = on; ed.refreshPreview() }
                    onSpriteClicked: (tag) => { ed.heroTag = tag; infoTabs.currentIndex = 3 }
                    onKeySprite: (tag, kx, ky) => ed.keyFrame(ed.boxOf(tag), { x: kx, y: ky }, false)
                    onZoomSprite: (tag, f) => {
                        const b = ed.boxOf(tag)
                        if (b) ed.keyFrame(b, { zoom: Math.max(0.2, Math.min(3, b.zoom * f)) }, false)
                    }
                }
                TabBar {
                    id: infoTabs
                    Layout.fillWidth: true
                    background: Rectangle { color: Theme.bg2 }
                    DarkTab { text: qsTr("Проблемы") + (ed.issues.length ? " (" + ed.issues.length + ")" : ""); accentColor: ed.errors ? Theme.bad : ed.warnings ? Theme.warn : Theme.good }
                    DarkTab { text: qsTr("Сцена") }
                    DarkTab { text: qsTr("Код Ren'Py") }
                    DarkTab { text: qsTr("◆ Герой"); accentColor: Theme.gold }
                }
                StackLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    currentIndex: infoTabs.currentIndex

                    // ---- problems
                    Item {
                        readonly property int fixable: ed.issues.filter(i => i.fixMode > 0).length
                        // «Починить всё»: every fix the doctor offers, in one go (the old text stays in the history)
                        Rectangle {
                            id: fixAllBar
                            visible: parent.fixable > 0
                            width: parent.width
                            height: visible ? 42 : 0
                            color: Theme.bg2
                            Text {
                                x: 12; anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - fixAllBtn.width - 36
                                elide: Text.ElideRight
                                text: qsTr("Доктор может сам починить: ") + parent.parent.fixable
                                color: Theme.dim; font.family: Theme.ui; font.pixelSize: 14
                            }
                            PillButton {
                                id: fixAllBtn
                                anchors.right: parent.right; anchors.rightMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                accent: true
                                text: qsTr("🩺 Починить всё")
                                onClicked: ed.fixAll()
                            }
                        }
                        ListView {
                            id: issueList
                            anchors.fill: parent
                            anchors.topMargin: fixAllBar.height + 6
                            anchors.margins: 6
                            clip: true
                            spacing: 2
                            model: ed.issues
                            ScrollBar.vertical: ScrollBar {}
                            delegate: Rectangle {
                                width: issueList.width
                                height: Math.max(34, msg.implicitHeight + 14)
                                radius: 6
                                color: ia.containsMouse ? Theme.panel3 : "transparent"
                                Rectangle { x: 10; anchors.verticalCenter: parent.verticalCenter; width: 10; height: 10; radius: 5; color: Theme.levelColor(modelData.level) }
                                Text { x: 30; anchors.verticalCenter: parent.verticalCenter; text: modelData.line > 0 ? qsTr("стр. ") + modelData.line : qsTr("файл"); color: Theme.dim; font.family: Theme.mono; font.pixelSize: 13; width: 70 }
                                Text {
                                    id: msg
                                    x: 104; width: parent.width - 114 - (fixBtn.visible ? fixBtn.width + 10 : 0)
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.msg; wrapMode: Text.Wrap
                                    color: Theme.text; font.family: Theme.ui; font.pixelSize: 14
                                }
                                MouseArea { id: ia; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: modelData.line > 0 ? code.gotoLine(modelData.line) : Engine.revealFile(modelData.file) }
                                PillButton {
                                    id: fixBtn
                                    visible: modelData.fixMode > 0
                                    anchors.right: parent.right; anchors.rightMargin: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.min(implicitWidth, 190)
                                    dark: true
                                    text: qsTr("Починить")
                                    onClicked: ed.fixOne(modelData)
                                    ToolTip.visible: hovered
                                    ToolTip.text: modelData.fixMode === 3 ? qsTr("Убрать эту строку")
                                                : modelData.fixMode === 1 ? qsTr("Строка станет: ") + modelData.fix.trim()
                                                : qsTr("Допишу: ") + modelData.fix.trim()
                                }
                            }
                        }
                        Column {
                            anchors.centerIn: parent
                            visible: ed.issues.length === 0
                            spacing: 8
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "✓"; color: Theme.good; font.pixelSize: 42 }
                            Text { text: qsTr("Проблем нет — жми «Играть»"); color: Theme.dim; font.family: Theme.ui; font.pixelSize: 16 }
                        }
                    }

                    // ---- scene state at the cursor
                    Flickable {
                        clip: true
                        contentHeight: sceneCol.implicitHeight + 20
                        Column {
                            id: sceneCol
                            x: 14; y: 12
                            width: parent.width - 28
                            spacing: 10
                            Row {
                                spacing: 12
                                Rectangle {
                                    width: 128; height: 72; radius: 6; clip: true; color: "#111"
                                    Image { anchors.fill: parent; source: ed.scene.bg && (ed.scene.bg.indexOf("bg ") === 0 || ed.scene.bg.indexOf("cg ") === 0) ? "image://gb/" + ed.scene.bg.substring(0, 2) + "/" + encodeURIComponent(ed.scene.bg.substring(3)) : ""; sourceSize: Qt.size(256, 144); asynchronous: true; fillMode: Image.PreserveAspectCrop }
                                }
                                Column {
                                    anchors.verticalCenter: parent.verticalCenter
                                    Text { text: qsTr("Фон"); color: Theme.dim; font.family: Theme.ui; font.pixelSize: 13 }
                                    Text { text: (ed.scene.bg || "—") + "   ·   " + (ed.scene.time === "day" ? qsTr("день") : ed.scene.time === "sunset" ? qsTr("вечер") : ed.scene.time === "night" ? qsTr("ночь") : qsTr("пролог")) + (ed.scene.music ? "   ·   ♪ " + ed.scene.music : "") + (ed.scene.weather ? "   ·   " + ed.scene.weather : "") + (ed.scene.filter ? qsTr("   ·   фильтр ") + ed.scene.filter : ""); color: Theme.text; font.family: Theme.mono; font.pixelSize: 15 }
                                }
                            }
                            Text { text: qsTr("На сцене"); color: Theme.dim; font.family: Theme.ui; font.pixelSize: 13 }
                            Flow {
                                width: parent.width
                                spacing: 8
                                Repeater {
                                    model: ed.scene.sprites || []
                                    Rectangle {
                                        width: 110; height: 138; radius: 8
                                        color: Theme.bg; border.color: Theme.charColor(modelData.image.split(" ")[0])
                                        Image {
                                            anchors.fill: parent; anchors.bottomMargin: 34
                                            source: "image://gb/face/" + encodeURIComponent(modelData.image)
                                            sourceSize: Qt.size(110, 110); asynchronous: true; fillMode: Image.PreserveAspectFit
                                            mirror: modelData.mirror
                                        }
                                        Column {
                                            anchors.bottom: parent.bottom; anchors.bottomMargin: 4
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            Text { anchors.horizontalCenter: parent.horizontalCenter; width: 104; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: modelData.image; color: Theme.charColor(modelData.image.split(" ")[0]); font.family: Theme.mono; font.pixelSize: 12 }
                                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.mirror ? qsTr("⇋ зеркально") : ""; color: Theme.dim; font.family: Theme.mono; font.pixelSize: 11 }
                                        }
                                    }
                                }
                                Text { visible: !(ed.scene.sprites && ed.scene.sprites.length); text: qsTr("никого"); color: Theme.faint; font.family: Theme.ui; font.pixelSize: 14 }
                            }
                            Text { visible: !!ed.scene.text; text: qsTr("Говорит"); color: Theme.dim; font.family: Theme.ui; font.pixelSize: 13 }
                            Text {
                                visible: !!ed.scene.text
                                width: parent.width; wrapMode: Text.Wrap
                                text: (ed.scene.name ? "<b>" + ed.scene.name + ":</b> " : "") + (ed.scene.text || "")
                                textFormat: Text.StyledText
                                color: Theme.text; font.family: Theme.ui; font.pixelSize: 15
                            }
                            Text {
                                visible: !!(ed.scene.ambience || ed.scene.sound || ed.scene.moment || ed.scene.nvl)
                                width: parent.width; wrapMode: Text.Wrap
                                text: [ed.scene.nvl ? qsTr("режим NVL") : "", ed.scene.ambience ? qsTr("≈ атмосфера ") + ed.scene.ambience : "",
                                       ed.scene.sound ? qsTr("♬ звук ") + ed.scene.sound : "", ed.scene.moment ? "✦ " + ed.scene.moment : ""].filter(x => x).join("   ·   ")
                                color: Theme.dim; font.family: Theme.mono; font.pixelSize: 14
                            }
                            Text { visible: !!(ed.scene.vars && ed.scene.vars.length); text: qsTr("Очки и флаги мода"); color: Theme.dim; font.family: Theme.ui; font.pixelSize: 13 }
                            Repeater {
                                model: ed.scene.vars || []
                                Rectangle {
                                    width: sceneCol.width
                                    height: varCol.implicitHeight + 12
                                    radius: 8
                                    color: modelData.here ? "#2a9bd35a" : Theme.panel2
                                    border.color: modelData.here ? Theme.accent : Theme.line
                                    Column {
                                        id: varCol
                                        x: 10; y: 6
                                        width: parent.width - 20
                                        spacing: 2
                                        Text {
                                            text: "<b>" + modelData.name + "</b> = " + modelData.init + (modelData.persistent ? qsTr("   <i>(постоянная — живёт между играми)</i>") : "") + (modelData.here ? qsTr("   ← меняется на этой строке") : "")
                                            textFormat: Text.StyledText
                                            color: Theme.text; font.family: Theme.ui; font.pixelSize: 14
                                        }
                                        Text {
                                            width: parent.width; wrapMode: Text.Wrap
                                            visible: !!modelData.changes
                                            text: modelData.changes
                                            color: Theme.dim; font.family: Theme.mono; font.pixelSize: 12
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // ---- generated Ren'Py code
                    Item {
                        ScrollView {
                            anchors.fill: parent
                            anchors.margins: 4
                            TextArea {
                                readOnly: true
                                selectByMouse: true
                                text: infoTabs.currentIndex === 2 ? Engine.compile(code.text) : ""
                                font.family: Theme.mono
                                font.pixelSize: 13
                                color: "#d8d8e4"
                                background: Rectangle { color: Theme.bg }
                            }
                        }
                    }

                    // ---- V2.1.2 «Герой»: the character's properties and keyframes (Filmora)
                    HeroInspector {
                        boxes: ed.heroBoxes
                        selected: ed.heroTag
                        autoKey: ed.autoKey
                        seconds: ed.keySeconds
                        onPick: (tag) => ed.heroTag = tag
                        onKey: (b, change, fresh) => ed.keyFrame(b, change, fresh)
                        onAutoKeyEdited: (on) => ed.autoKey = on
                        onSecondsEdited: (s) => ed.keySeconds = s
                    }
                }
            }
        }
    }

    // ---------------------------------------------------------------- the timeline (Ctrl+T)
    Timeline {
        id: timeline
        visible: ed.showTimeline
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: Math.min(300, Math.max(170, ed.height * 0.28))
        line: code.currentLine
        onGotoLine: (n) => code.gotoLine(n)
        onEditLine: (n) => { code.gotoLine(n); ed.editLine() }
        onMoveLine: (from, to) => {
            code.moveLine(from, to)
            previewTimer.restart(); lintTimer.restart(); saveTimer.restart()
        }
        onCloseMe: ed.showTimeline = false
        // ◆ a keyframe: the character's last «показать» above, at the next place, with «move» (Ren'Py glides it there)
        onAddKeyframe: (tag) => {
            const n = code.currentLine
            let src = ""
            for (let i = n; i >= 1 && !src; --i) {
                const t = code.lineText(i).trim()
                const w = t.split(/\s+/)
                if (/^(показать|show)$/i.test(w[0]) && w[1] === tag) src = t
                else if (/^:/.test(t)) break
            }
            if (!src) { Engine.toast(qsTr("Сначала покажи персонажа в этой сцене — ключевой кадр двигает его с места"), 1); return }
            const places = ["fleft", "left", "cleft", "center", "cright", "right", "fright"]
            const effects = ["dissolve", "dissolve2", "dspr", "fade", "fade2", "fade3", "hpunch", "move", "moveinleft", "moveinright",
                             "moveoutleft", "moveoutright", "none", "pixellate", "vpunch"]
            let w = src.split(/\s+/).filter(x => effects.indexOf(x) < 0)
            let at = "center"
            for (const x of w) if (places.indexOf(x) >= 0) at = x
            w = w.filter(x => places.indexOf(x) < 0)
            const next = places.indexOf(at) >= 3 ? "left" : "right"
            code.insertAfterLine(n, w.join(" ") + " " + next + " move")
            previewTimer.restart(); lintTimer.restart(); saveTimer.restart()
            Engine.toast(qsTr("Ключевой кадр: персонаж плавно переедет. Тащи его в превью — место поменяется на этой строке"), 0)
        }
    }

    // ---------------------------------------------------------------- big preview (reading mode)
    Rectangle {
        id: big
        property bool open: false
        anchors.fill: parent
        z: 20
        color: "#f00a070d"
        opacity: open ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 220 } }
        focus: open
        Keys.onEscapePressed: open = false
        Keys.onLeftPressed: ed.stepLine(-1)
        Keys.onRightPressed: ed.stepLine(1)
        Keys.onSpacePressed: ed.stepLine(1)
        onOpenChanged: if (open) forceActiveFocus(); else code.focusEditor()
        MouseArea { anchors.fill: parent; onClicked: ed.stepLine(1) }
        Item {
            readonly property real s: Math.min((parent.width - 60) / 1280, (parent.height - 90) / 720)
            width: 1280 * s; height: 720 * s
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -14
            Rectangle { anchors.fill: parent; color: "black" }
            SmoothImage { anchors.fill: parent; source: ed.previewSrc; fade: 160 }
        }
        Text {
            anchors.bottom: parent.bottom; anchors.bottomMargin: 16
            anchors.horizontalCenter: parent.horizontalCenter
            text: qsTr("строка ") + code.currentLine + qsTr(" из ") + code.starts.length + qsTr("   ·   клик / → / пробел — дальше   ·   ← — назад   ·   Esc — выйти")
            color: Theme.dim; font.family: Theme.ui; font.pixelSize: 15
        }
    }
}
