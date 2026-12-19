class_name About
## Options > About: what the game keeps and sends (nothing), the licences it ships under, and which assets AI tools
## made. The texts are compiled in rather than shipped as files: the APK's export filter ("all_resources") would
## drop a .txt, and the SIL OFL text is one text for all five fonts (the test compares it with fonts/LICENSE-*.txt).
## Godot's own text and copyright list come from the engine (Engine.get_license_text / get_copyright_info).
## Facts: docs/PRIVACY.md, godot/fonts/LICENSE-*.txt, godot/models/textures/CREDITS.md, godot/textures/README.md,
## docs/MODELS.md, docs/VOICES.md, tools/fal_cache.json, tools/audio, godot/audio/README.md.

const PRIVACY := """Broken Skies: Rift Survivors collects no data. It has no accounts, no ads, no analytics and no tracking, and it makes no network connections of its own: the game works offline and sends nothing to the developer or anyone else.

The Play Store version offers one optional purchase, the coffee unlock. Google Play takes the payment and keeps its record under your Google account; the game never sees your payment details. It asks Google Play whether you own the unlock and stores only the answer (unlocked or not) in a small file on this phone, apart from your save. The Google Play Billing library it includes talks to Google. Acts that are free on weekends use this phone's clock only.

Your progress, settings, a backup copy of your save and a short play log (the days you played, minutes, runs and wins per mode, and what ended your runs) are kept in the game's own storage on this phone. They never leave it. Uninstalling the game deletes them.

Copy save and Copy report put text on your phone's clipboard only when you tap them. Copy report writes information including the app version, the OS name, your phone model, Android version, CPU count, memory, graphics card name and driver, screen size, sound settings, graphics settings, the graphics self-test results, last benchmark, the startup line, the date and time, the game's recent log and the play log. It sends nothing, and where you paste the text is your choice.

Permissions: vibration, for haptic feedback (you can turn it off in Options > Game > Haptics) and, in the Play Store version, the billing permission and network access, which the Google Play Billing library needs to reach Google Play. The sideload APK has vibration only.

The game is not directed at children under 13 and collects no data from anyone.

The same text is in docs/PRIVACY.md in the game's repository, which is the policy linked from the store listing."""

## each font family and its copyright notice, exactly as the first line of godot/fonts/LICENSE-*.txt has it (the test requires it)
const FONTS := [
	["Alegreya Sans", "Copyright 2013 The Alegreya Sans Project Authors (https://github.com/huertatipografica/Alegreya-Sans) AlegreyaSans-ThinItalic.ttf: Copyright 2013 The Alegreya Sans Project Authors (https://github.com/huertatipografica/Alegreya-Sans) AlegreyaSans-Light.ttf: Copyright 2013 The Alegreya Sans Project Authors (https://github.com/huertatipografica/Alegreya-Sans) AlegreyaSans-LightItalic.ttf: Copyright 2013 The Alegreya Sans Project Authors (https://github.com/huertatipografica/Alegreya-Sans) AlegreyaSans-Regular.ttf: Copyright 2013 The Alegreya Sans Project Authors (https://github.com/huertatipografica/Alegreya-Sans) AlegreyaSans-Italic.ttf: Copyright 2013 The Alegreya Sans Project Authors (https://github.com/huertatipografica/Alegreya-Sans) AlegreyaSans-Medium.ttf: Copyright 2013 The Alegreya Sans Project Authors (https://github.com/huertatipografica/Alegreya-Sans) AlegreyaSans-MediumItalic.ttf: Copyright 2013 The Alegreya Sans Project Authors (https://github.com/huertatipografica/Alegreya-Sans) AlegreyaSans-Bold.ttf: Copyright 2013 The Alegreya Sans Project Authors (https://github.com/huertatipografica/Alegreya-Sans) AlegreyaSans-BoldItalic.ttf: Copyright 2013 The Alegreya Sans Project Authors (https://github.com/huertatipografica/Alegreya-Sans) AlegreyaSans-ExtraBold.ttf: Copyright 2013 The Alegreya Sans Project Authors (https://github.com/huertatipografica/Alegreya-Sans) AlegreyaSans-ExtraBoldItalic.ttf: Copyright 2013 The Alegreya Sans Project Authors (https://github.com/huertatipografica/Alegreya-Sans) AlegreyaSans-Black.ttf: Copyright 2013 The Alegreya Sans Project Authors (https://github.com/huertatipografica/Alegreya-Sans) AlegreyaSans-BlackItalic.ttf: Copyright 2013 The Alegreya Sans Project Authors (https://github.com/huertatipografica/Alegreya-Sans)"],
	["Cinzel", "Copyright 2020 The Cinzel Project Authors (https://github.com/NDISCOVER/Cinzel)"],
	["Cinzel Decorative", "Copyright  2012 Natanael Gama (info@ndiscovered.com), with Reserved Font Name 'Cinzel' CinzelDecorative-Bold.ttf: Copyright  2012 Natanael Gama (info@ndiscovered.com), with Reserved Font Name 'Cinzel' CinzelDecorative-Black.ttf: Copyright  2012 Natanael Gama (info@ndiscovered.com), with Reserved Font Name 'Cinzel'"],
	["EB Garamond", "Copyright 2017 The EB Garamond Project Authors (https://github.com/octaviopardo/EBGaramond12) EBGaramond-Italic[wght].ttf: Copyright 2017 The EB Garamond Project Authors (https://github.com/octaviopardo/EBGaramond12)"],
	["Marcellus SC", "Copyright (c) 2012 by Brian J. Bonislawsky DBA Astigmatic (AOETI) (astigma@astigmatic.com), with Reserved Font Name \"Marcellus\""],
]

const FONTS_INTRO := "Fonts: Alegreya Sans, Cinzel, Cinzel Decorative, EB Garamond and Marcellus SC are used under the SIL Open Font License, Version 1.1."

## the licence text every one of the five LICENSE files carries after its copyright line
const OFL := r"""This Font Software is licensed under the SIL Open Font License, Version 1.1.
This license is copied below, and is also available with a FAQ at:
http://scripts.sil.org/OFL


-----------------------------------------------------------
SIL OPEN FONT LICENSE Version 1.1 - 26 February 2007
-----------------------------------------------------------

PREAMBLE
The goals of the Open Font License (OFL) are to stimulate worldwide
development of collaborative font projects, to support the font creation
efforts of academic and linguistic communities, and to provide a free and
open framework in which fonts may be shared and improved in partnership
with others.

The OFL allows the licensed fonts to be used, studied, modified and
redistributed freely as long as they are not sold by themselves. The
fonts, including any derivative works, can be bundled, embedded,
redistributed and/or sold with any software provided that any reserved
names are not used by derivative works. The fonts and derivatives,
however, cannot be released under any other type of license. The
requirement for fonts to remain under this license does not apply
to any document created using the fonts or their derivatives.

DEFINITIONS
"Font Software" refers to the set of files released by the Copyright
Holder(s) under this license and clearly marked as such. This may
include source files, build scripts and documentation.

"Reserved Font Name" refers to any names specified as such after the
copyright statement(s).

"Original Version" refers to the collection of Font Software components as
distributed by the Copyright Holder(s).

"Modified Version" refers to any derivative made by adding to, deleting,
or substituting -- in part or in whole -- any of the components of the
Original Version, by changing formats or by porting the Font Software to a
new environment.

"Author" refers to any designer, engineer, programmer, technical
writer or other person who contributed to the Font Software.

PERMISSION & CONDITIONS
Permission is hereby granted, free of charge, to any person obtaining
a copy of the Font Software, to use, study, copy, merge, embed, modify,
redistribute, and sell modified and unmodified copies of the Font
Software, subject to the following conditions:

1) Neither the Font Software nor any of its individual components,
in Original or Modified Versions, may be sold by itself.

2) Original or Modified Versions of the Font Software may be bundled,
redistributed and/or sold with any software, provided that each copy
contains the above copyright notice and this license. These can be
included either as stand-alone text files, human-readable headers or
in the appropriate machine-readable metadata fields within text or
binary files as long as those fields can be easily viewed by the user.

3) No Modified Version of the Font Software may use the Reserved Font
Name(s) unless explicit written permission is granted by the corresponding
Copyright Holder. This restriction only applies to the primary font name as
presented to the users.

4) The name(s) of the Copyright Holder(s) or the Author(s) of the Font
Software shall not be used to promote, endorse or advertise any
Modified Version, except to acknowledge the contribution(s) of the
Copyright Holder(s) and the Author(s) or with their explicit written
permission.

5) The Font Software, modified or unmodified, in part or in whole,
must be distributed entirely under this license, and must not be
distributed under any other license. The requirement for fonts to
remain under this license does not apply to any document created
using the Font Software.

TERMINATION
This license becomes null and void if any of the above conditions are
not met.

DISCLAIMER
THE FONT SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,
EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO ANY WARRANTIES OF
MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT
OF COPYRIGHT, PATENT, TRADEMARK, OR OTHER RIGHT. IN NO EVENT SHALL THE
COPYRIGHT HOLDER BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY,
INCLUDING ANY GENERAL, SPECIAL, INDIRECT, INCIDENTAL, OR CONSEQUENTIAL
DAMAGES, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING
FROM, OUT OF THE USE OR INABILITY TO USE THE FONT SOFTWARE OR FROM
OTHER DEALINGS IN THE FONT SOFTWARE.
"""

const CC0 := """Models: the Breachspawn, Treasure Gremlin, Fractal and Fractal Shard foes and the Act V Shardlings and Skitterers are built from CC0 (public domain) packs: KayKit's Character Pack: Skeletons by Kay Lousberg (kaylousberg.com) and Quaternius' Ultimate Monsters (quaternius.com).

Textures: the ground is tiled CC0 sets from ambientCG (ambientcg.com). The Rift Guardian's steel is ambientCG's Metal027 and its stone is Poly Haven's rock_face_03 (polyhaven.com), also CC0.

No attribution is required for CC0 work; credit is given anyway."""

const AI := """Some of the game's art and sound were made with AI tools. All of them were run through the fal.ai service.

3D models. Meshy made the four exiles (the Warden, Sparkcaller, Emberwitch and Stormwright) and two bosses (the act Tyrant and the Shard Herald), and rigged and animated them; Meshy's rigging also built the skeletons of the five foes. Hunyuan3D 3.1 made the meshes of five foes (the Shardling, Skitterer, Shardhulk, Glassmaw and Ramshard) and eight props (the tree, dead tree, rock, bush, arch, wall, pillar and bones). TRELLIS 2 (Microsoft, MIT licence) made the crystal prop, the Act V set pieces and the Act V boss. Each model started from a concept image made with FLUX.1 [schnell] (the Act V boss: FLUX.1 dev) and was then cleaned up, reduced and recoloured in Blender by scripts in the game's repository.

Voices and sound effects. ElevenLabs made the 61 spoken lines of the four exiles, the narrator and the bosses, and 33 of the game's sound effects (ElevenLabs Multilingual v2 for speech, ElevenLabs sound effects for the rest).

Made by code, not by AI. The whole score is synthesised by Python scripts (tools/audio), as are 28 sound effects: weapons, hits, elemental reactions, kills, pickups and the boss warnings. The logo, icon and the UI frames are drawn by a script (tools/make_art.py). The Rift Guardian model is built in Blender from a script.

Check the terms of fal.ai, Meshy, Tencent Hunyuan3D, Microsoft TRELLIS and ElevenLabs for the use of generated output."""

## [title, body] in the order the page shows them
static func sections() -> Array:
	return [["Privacy", PRIVACY], ["Licences", licences_text()], ["AI-made assets", AI]]

static func licences_text() -> String:
	var t := PackedStringArray()
	t.append("Godot Engine\n\n" + unwrap(Engine.get_license_text()))
	t.append("Godot Engine's copyright and the third-party software inside it (name: copyright holders (licence)):\n" + godot_copyrights())
	var info := Engine.get_license_info()
	var names := info.keys()
	names.sort()
	t.append("The full text of the %d licences those components use follows." % names.size())
	for n in names:
		t.append("Licence text: " + String(n) + "\n\n" + unwrap(String(info[n])))
	t.append(FONTS_INTRO)
	for f in FONTS:
		t.append(f[0] + ": " + f[1])
	t.append(unwrap(OFL))
	t.append(CC0)
	return "\n\n".join(t)

## Every licence an entry of Engine.get_copyright_info() names, split at "and" / "or" ("Expat and Zlib" -> Expat, Zlib).
static func godot_licence_names() -> Array:
	var out: Array = []
	for c in Engine.get_copyright_info():
		for p in c.get("parts", []):
			for part in String(p.get("license", "")).split(" and ", false):
				for n in part.split(" or ", false):
					n = n.strip_edges()
					if n != "" and not out.has(n): out.append(n)
	return out

## A licence text keeps its paragraphs but loses its hard line breaks, which a phone's narrow label would show as ragged lines.
static func unwrap(t: String) -> String:
	var nl := RegEx.new()
	nl.compile("(?<!\\n)\\n(?!\\n)")
	return nl.sub(t.strip_edges(), " ", true)

## One line a component of Engine.get_copyright_info(): "Name: holders (licence)".
static func godot_copyrights() -> String:
	var lines := PackedStringArray()
	for c in Engine.get_copyright_info():
		var who: Array = []
		var lic: Array = []
		for p in c.get("parts", []):
			for h in p.get("copyright", []):
				var s := String(h).strip_edges()
				if s != "" and not who.has(s): who.append(s)
			var l := String(p.get("license", ""))
			if l != "" and not lic.has(l): lic.append(l)
		lines.append("%s: %s (%s)" % [c.get("name", "?"), "; ".join(PackedStringArray(who)), ", ".join(PackedStringArray(lic))])
	return "\n".join(lines)

## Fills a Screens sheet: each section's heading, then its paragraphs.
static func fill(v: VBoxContainer) -> void:
	for s in sections():
		var h := UIKit.label(String(s[0]).to_upper(), 24, UIKit.GOLD, true, "display")
		h.add_theme_constant_override("line_spacing", 0)
		v.add_child(h)
		v.add_child(UIKit.divider())
		for para in String(s[1]).split("\n\n", false):
			var l := UIKit.label(para, 15, UIKit.TEXT, true)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			v.add_child(l)
