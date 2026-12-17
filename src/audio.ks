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

    # pitch snapshot
    sys |> fmod.event.instance("{0a3e5374-75a0-4660-aaf8-1a6220daac10}") |> fmod.event.start;

    { .sys }
);

const update = (audio :: Audio, camera :: geng.Camera, velocity :: Vec3, time_scale :: Float32) => (
    let rotation = Mat4.rotate_z(Angle.sub(camera.rotation, Angle.from_degrees(90)))
        |> Mat4.mul_mat(Mat4.rotate_x(Angle.sub(Angle.from_degrees(90), camera.attack)));

    let dir = (v :: Vec3) -> Vec3 => Mat4.mul_vec(rotation, { ...v, 0 }) |> Vec4.xyz;

    let { px, py, pz } = Vec3.add(camera.position, dir({ 0, 0, camera.distance }));
    let { vx, vy, vz } = velocity;
    let { fx, fy, fz } = dir({ 0, 0, -1 });
    let { ux, uy, uz } = dir({ 0, 1, 0 });

    # kinda ugly fixing later when adding multiple listeners
    fmod.system.set_listener(
        audio.sys,
        { px, py, pz }, # pos
        { vx, vy, vz }, # vel
        { fx, fy, fz }, # forward
        { ux, uy, uz }, # up
    );

    fmod.system.set_param(audio.sys, "time_scale", time_scale);
    fmod.system.update(audio.sys)
);

# helpers for playing sfx without guid copypasta
const sfx = (
    module:

    const player = (
        module:  

        const scale = (
            audio :: Audio,
            dir :: Float32,
        ) -> fmod.event.EventInstance => (
            const id = "{0af94c7d-c56b-47ff-b31b-d5011144a6ff}";

            let instance = fmod.event.instance(audio.sys, id)
                |> fmod.event.set_param("scale_dir", dir)
                |> fmod.event.start;
            fmod.event.release(instance);
            instance
        );
    );

    const world = (
        module:
        
        const impact = (
            audio :: Audio,
            material :: &str,
            intensity :: Float32,
            position :: Vec3,
            velocity :: Vec3,
            spatial :: Bool,
        ) => (
            const id = "{7a9e38a2-40ab-4f06-bae8-e175f08b6c1f}";
            let { px, py, pz } = position;
            let { vx, vy, vz } = velocity;

            fmod.event.instance(audio.sys, id)
                |> fmod.event.set_label("material", material)
                |> fmod.event.set_param("intensity", intensity)
                |> fmod.event.set_param("spatial", if spatial then 1 else 0)
                |> fmod.event.set_3d({ px, py, pz }, { vx, vy, vz })
                |> fmod.event.play;
        );
    );
);
