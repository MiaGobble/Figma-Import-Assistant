import { defineConfig } from "vitepress";

export default defineConfig({
	title: "Figma Importer Assistant",
	description:
		"Import Figma UI into Roblox Studio with Sync Host, Open Cloud images, and image mapping.",
	lang: "en-US",
	cleanUrls: true,
	lastUpdated: true,
	appearance: "dark",

	head: [
		["link", { rel: "icon", type: "image/png", href: "/icon.png" }],
		[
			"link",
			{ rel: "preconnect", href: "https://fonts.googleapis.com" },
		],
		[
			"link",
			{
				rel: "preconnect",
				href: "https://fonts.gstatic.com",
				crossorigin: "",
			},
		],
		[
			"link",
			{
				rel: "stylesheet",
				href: "https://fonts.googleapis.com/css2?family=Inter:wght@400;500;600;700&family=Roboto+Mono:wght@400;500&display=swap",
			},
		],
	],

	themeConfig: {
		logo: "/icon.png",
		siteTitle: "Figma Importer",

		nav: [
			{ text: "Guide", link: "/intro" },
			{
				text: "Install",
				items: [
					{
						text: "Roblox plugin",
						link: "https://create.roblox.com/store/asset/17426771250/Figma-Importer-Assistant",
					},
					{
						text: "Figma plugin",
						link: "https://www.figma.com/community/plugin/1474417780898732294/roblox-figma-importer-assistant",
					},
					{
						text: "Sync Host installers",
						link: "https://github.com/MiaGobble/Figma-Import-Assistant/releases",
					},
				],
			},
			{
				text: "DevForum",
				link: "https://devforum.roblox.com/t/v120-figma-importer-assistant-a-faster-way-to-create-your-ui/2961561",
			},
		],

		sidebar: [
			{
				text: "Guide",
				items: [
					{ text: "Getting Started", link: "/intro" },
					{ text: "How to Import", link: "/how-to-import" },
					{ text: "Clipboard Import", link: "/clipboard-import" },
					{ text: "Using the Editor", link: "/using-the-editor" },
					{ text: "Import Settings", link: "/import-settings" },
					{ text: "Tags", link: "/tags" },
					{ text: "Image Mapping", link: "/image-mapping" },
					{ text: "Using with AI", link: "/using-with-ai" },
					{ text: "Common Issues", link: "/common-issues" },
				],
			},
			{
				text: "Mapping",
				items: [
					{ text: "Shadows", link: "/shadows" },
					{ text: "Gradients", link: "/gradients" },
					{ text: "Corners", link: "/corners" },
					{ text: "Text and Strokes", link: "/text-and-strokes" },
					{ text: "Auto Layout", link: "/auto-layout" },
				],
			},
		],

		socialLinks: [
			{
				icon: "github",
				link: "https://github.com/MiaGobble/Figma-Import-Assistant",
			},
		],

		footer: {
			message:
				'Made with ❤️ by Mia Gobble · <a href="https://ko-fi.com/igottic" target="_blank" rel="noreferrer">Support me on Ko-fi</a>',
		},

		editLink: {
			pattern:
				"https://github.com/MiaGobble/Figma-Import-Assistant/edit/main/docs/:path",
			text: "Edit this page",
		},

		search: {
			provider: "local",
		},

		outline: {
			level: [2, 3],
		},
	},
});
