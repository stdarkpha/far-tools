// Stock buttons ignore the Custom roundness.
const fs = require("fs"), path = require("path"), assert = require("assert")
const root = path.join(__dirname, "../src/qml")
for (const file of fs.readdirSync(root, { recursive: true }).filter(f => f.endsWith(".qml"))) {
    const text = fs.readFileSync(path.join(root, file), "utf8")
    assert(!/^\s*(component \w+: |delegate: )?(Tool)?Button \{/m.test(text) || file.endsWith("ActionToolButton.qml"), `${file}: use Global.Button / Global.ActionToolButton`)
}
console.log("ok")
