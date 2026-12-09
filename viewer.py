import argparse, binascii, time


def frames(buf):
    while True:
        i = buf.find(b"\xa5\x5a")
        if i < 0:
            buf[:] = buf[-1:]
            return
        del buf[:i]
        if len(buf) < 230:
            return
        p = bytes(buf[:230])
        if p[2] != 6 or binascii.crc_hqx(p[2:228], 0xFFFF) != int.from_bytes(
            p[228:230], "little"
        ):
            del buf[0]
            continue
        del buf[:230]
        yield int.from_bytes(p[3:5], "little"), p[5], [
            int.from_bytes(p[i : i + 6], "little") for i in range(6, 228, 6)
        ]


def main():
    import serial
    from serial.tools import list_ports

    a = argparse.ArgumentParser()
    a.add_argument("port", nargs="?")
    a.add_argument("--text", action="store_true")
    a.add_argument("--threshold", type=int, default=240000)
    a.add_argument("--list", action="store_true")
    args = a.parse_args()
    if args.list or not args.port:
        for p in list_ports.comports():
            print(p.device, p.description)
        return
    with serial.Serial(args.port, 115200, timeout=0) as ser:
        buf = bytearray()
        last = None
        if not args.text:
            import matplotlib.pyplot as plt
            from matplotlib.colors import Normalize

            plt.ion()
            fig, ax = plt.subplots()
            im = ax.imshow(
                [[0] * 4 for _ in range(4)],
                vmin=0,
                vmax=1,
                cmap="jet",
                interpolation="nearest",
                origin="upper",
                extent=(-33, 33, -20.5, 20.5),
                aspect="auto",
            )
            fig.colorbar(im, ax=ax, label="Relative smoothed energy")
            ax.set_xlabel("Horizontal angle (deg)")
            ax.set_ylabel("Vertical angle (deg)")
            labels = [
                ax.text(x, y, "", ha="center", va="center", color="white")
                for x, y in [
                    (x, y)
                    for y in (15.375, 5.125, -5.125, -15.375)
                    for x in (-24.75, -8.25, 8.25, 24.75)
                ]
            ]
            fig.tight_layout()
        while args.text or plt.fignum_exists(fig.number):
            buf.extend(ser.read(ser.in_waiting or 1))
            for seq, led, e in frames(buf):
                raw, smooth, mic = e[:16], e[16:32], e[32:]
                best, second = sorted(smooth, reverse=True)[:2]
                conf = 100 * (best - second) / best if best else 0
                if args.text:
                    print(
                        f"{seq:5} LED={led:04b} Q={conf:5.1f}% raw={raw} smooth={smooth} mic={mic}",
                        flush=True,
                    )
                last = (seq, led, raw, smooth, conf)
            if not args.text:
                if last:
                    seq, led, raw, s, conf = last
                    mx = max(s) or 1
                    active = max(raw) > args.threshold
                    im.set_data(
                        [
                            [s[4 * r + c] / mx if active else 0 for c in range(4)]
                            for r in range(4)
                        ]
                    )
                    for i, t in enumerate(labels):
                        t.set_text(f"{s[i]/mx:.2f}" if active else "")
                    ax.set_title(
                        f"Frame {seq} | beam contrast {conf:.1f}% | LED {led:04b}"
                    )
                    fig.canvas.draw_idle()
                plt.pause(0.05)
            else:
                time.sleep(0.01)


if __name__ == "__main__":
    main()
