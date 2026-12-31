import QtQuick

// What makes a record or a tape's reel turn: it gathers speed and slows down like a motor instead
// of freezing, and stays at the angle where it came to rest. Once still, it costs nothing.
QtObject {
    id: motor
    property bool on: false
    property real turnSeconds: 8 // one turn, at full speed
    property real angle: 0       // degrees
    property real speed: on ? 1 : 0
    Behavior on speed { NumberAnimation { duration: 700; easing.type: Easing.InOutSine } }
    property FrameAnimation clock: FrameAnimation {
        running: motor.on || motor.speed > 0
        onTriggered: motor.angle = (motor.angle + 360 * motor.speed * Math.min(0.1, frameTime) / Math.max(0.05, motor.turnSeconds)) % 360
    }
}
