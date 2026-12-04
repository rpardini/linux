# K11 v1: draft reply to Shawn Lin (2/2, &sdmmc cd-gpios)

**Sent by the user 2026-12-04 (edited from this draft):** <https://lore.kernel.org/all/fc865afc-8813-4127-a512-7f20d1b7ca23@pardini.net/>

DRAFT, not sent. The user sends it (e.g. `b4 mbox <msgid>` + their mail client), plain text, inline reply.

- In-Reply-To: `<8e4cd322-a3f3-40ac-8c4e-3531f0851251@rock-chips.com>`
- Subject: `Re: [PATCH 2/2] arm64: dts: rockchip: Add Seeed Studio reComputer RK3576 Dev Kit`
- To/Cc: reply-all (as on Shawn's mail)

```
On 01/12/2026 15:11, Shawn Lin wrote:
> > +&sdmmc {
> > +	bus-width = <4>;
> > +	cap-sd-highspeed;
> > +	disable-wp;
> > +	max-frequency = <200000000>;
> > +	no-mmc;
> > +	no-sdio;
> > +	pinctrl-names = "default";
> > +	pinctrl-0 = <&sdmmc0_clk &sdmmc0_cmd &sdmmc0_det &sdmmc0_bus4>;
> > +	sd-uhs-sdr104;
> > +	vmmc-supply = <&vcc3v3_sd_s0>;
> > +	vqmmc-supply = <&vccio_sd_s0>;
> > +	status = "okay";
> > +};
>
> Please change to use cd-gpios method for hot-plug support.

Hi Shawn,

Thanks for the review. I'll add

	cd-gpios = <&gpio0 RK_PA7 GPIO_ACTIVE_LOW>;

the same way as on the RK3576 EVB1 and the NanoPi R76S: sdmmc0_det
stays in pinctrl-0, and vmmc-supply was already the GPIO-switched
regulator (SDMMC_PWREN, GPIO0_B6).

With the cd-gpios, with the controller runtime-suspended (idle for
several minutes), card removal and insertion are both detected through
the GPIO interrupt, and the card comes up at UHS-I SDR104 (198 MHz)
with clean reads, also when reinserted after another idle period.

I'll send v2 with this change shortly.

Thanks,
Ricardo
```

Notes for the user:
- The quote date line uses Shawn's local time converted to CET (22:11 +0800 = 15:11 +0100); adjust to your client's format.
- Left out on purpose: the flaky 64 GB card (its init fails at 400 kHz before any UHS switch, same as before cd-gpios; not related to the change).
