import QtQuick
import QtTest
import "../modules/roll/roll.js" as R

TestCase {
    name: "roll"
    function test_keyframes() {
        compare(R.keyframes("swing"), { axis: { x: 0, y: 1, z: 0 }, angles: [0, -22, 0] })
        compare(R.keyframes("cardflip").angles, [0, 90, 0])
        compare(R.keyframes("tumble").axis, { x: 1, y: 0, z: 0 })
        compare(R.keyframes("barrel").angles, [0, 180, 360])
        compare(R.keyframes("off"), null)
        compare(R.keyframes("zzz"), R.keyframes("swing"))
    }
    function test_rect() {
        compare(R.rect('{"at":[10,40],"size":[800,600],"class":"kitty"}'), { x: 10, y: 40, w: 800, h: 600 })
        compare(R.rect("not json"), null)
        compare(R.rect('{"at":[1]}'), null)
    }
    function test_windows_move_restore() {
        const j = '[[{"name":"global","overridden":true,"bezier":"default","enabled":true,"speed":8,"style":""},{"name":"windowsMove","overridden":true,"bezier":"snap","enabled":true,"speed":2.5,"style":"slide"}],[{"name":"snap"}]]'
        compare(R.windowsMove(j), "windowsMove,1,2.5,snap,slide")
        compare(R.windowsMove('[[{"name":"windowsMove","overridden":false,"bezier":"default","enabled":true,"speed":7,"style":""}]]'), "windowsMove,1,7,default")
        compare(R.windowsMove("junk"), "")
        compare(R.moveBatch("l", "windowsMove,1,2.5,snap,slide"), "keyword animation windowsMove,0 ; dispatch movewindow l ; keyword animation windowsMove,1,2.5,snap,slide")
        compare(R.moveBatch("x", "a"), "")
    }
}
