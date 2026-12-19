import QtQuick
import Caelestia
import Caelestia.Config
import Caelestia.Multimedia
import Caelestia.Shaders
import Caelestia.State
import qs.services

Item {
    id: root

    readonly property transitionShader shader: {
        CUtils.dependency(Config.background.wallpaperTransition);
        let transition = CUtils.enumToString(Config.background, "wallpaperTransition");
        if (!transition)
            return Shaders.crossfade;

        transition = transition[0].toLowerCase() + transition.slice(1);
        return Shaders[transition] ?? Shaders.crossfade;
    }

    property string source: Wallpapers.current
    property bool playing: true
    property real transitionProgress: 1
    readonly property bool transitioning: transitionProgress < 1
    property ShaderEffectSource from
    property ShaderEffectSource pending

    function startTransition(capture: ShaderEffectSource): void {
        pending = null;
        capture.visible = false;
        from?.destroy();
        from = capture;
        transitionProgress = 0;
        live.source = source;
        if (live.ready)
            transitionAnim.start();
    }

    onSourceChanged: {
        if (!live.source) {
            live.source = source;
            return;
        }

        transitionAnim.stop();
        if (pending)
            return;

        pending = captureComponent.createObject(root, {
            sourceItem: transitioning ? transition : live
        });
        pending.scheduleUpdate();
    }

    // A capture that isn't live keeps its texture until it's destroyed
    onTransitioningChanged: {
        if (!transitioning)
            from.destroy();
    }

    Component.onCompleted: live.source = source

    NumberAnimation on transitionProgress {
        id: transitionAnim

        running: false
        duration: root.shader.duration * Tokens.anim.durations.scale
        easing: root.shader.easing
        to: 1
    }

    Component {
        id: captureComponent

        ShaderEffectSource {
            anchors.fill: parent
            z: -1
            live: false

            onScheduledUpdateCompleted: root.startTransition(this)
        }
    }

    Visual {
        id: live

        anchors.fill: parent
        playing: PersistentState.wallpaperPlaying && root.playing
        unloadDelay: 10000
        animate: false
        layer.enabled: root.transitioning

        onReadyChanged: {
            if (ready && root.transitioning && !root.pending && source === root.source)
                transitionAnim.start();
        }
    }

    Loader {
        id: transition

        anchors.fill: parent
        active: root.transitioning

        sourceComponent: ShaderEffect {
            property Item from: root.from
            property Item to: live
            property real progress: root.transitionProgress

            vertexShader: Shaders.passthrough
            fragmentShader: root.shader.url
        }
    }
}
