use (import "./__deps__.ks").*;

module:

const Audio = newtype {
    .sys :: fmod.System
};

const init = () -> Audio => (
    let sys = fmod.init({
        .max_channels = 512,
        .handedness = :Right,
        .up = { 0, 0, 1 },
        .forward = { 0, 1, 0 }
    });

    sys |> fmod.bank.load("assets/banks/Desktop/Master.bank");
    sys |> fmod.bank.load("assets/banks/Desktop/Master.strings.bank");

    { .sys }
);

const update = (audio :: Audio) => (
    fmod.system.update(audio.sys)
);

# helpers for playing sfx without guid copypasta
const sfx = (
    module:

    const impact = (audio :: Audio, material :: &str, intensity :: Float32) => (
        const id = "{7a9e38a2-40ab-4f06-bae8-e175f08b6c1f}";

        fmod.event.instance(audio.sys, id)
            |> fmod.event.set_label("material", material)
            |> fmod.event.set_parameter("intensity", intensity)
            |> fmod.event.play;
    );
);
