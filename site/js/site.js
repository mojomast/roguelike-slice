(function () {
	"use strict";
	document.documentElement.classList.add("js");
	var toggle = document.querySelector(".nav-toggle");
	var nav = document.getElementById("site-nav");
	if (toggle && nav) {
		toggle.hidden = false;
		function closeNav(returnFocus) {
			toggle.setAttribute("aria-expanded", "false");
			nav.classList.remove("is-open");
			if (returnFocus) toggle.focus();
		}
		toggle.addEventListener("click", function () {
			var open = toggle.getAttribute("aria-expanded") !== "true";
			toggle.setAttribute("aria-expanded", String(open));
			nav.classList.toggle("is-open", open);
		});
		nav.addEventListener("click", function (event) {
			if (event.target.closest("a")) closeNav(false);
		});
		document.addEventListener("keydown", function (event) {
			if (event.key === "Escape" && toggle.getAttribute("aria-expanded") === "true") closeNav(true);
		});
	}

	// Motion is an explicit choice. The initial page downloads only the still image.
	var video = document.querySelector(".hero-video");
	var motionToggle = document.querySelector(".motion-toggle");
	if (video && motionToggle) {
		var motion = window.matchMedia("(prefers-reduced-motion: reduce)");
		motionToggle.hidden = false;
		function reflectPlayback() {
			motionToggle.setAttribute("aria-pressed", String(!video.paused));
			motionToggle.textContent = video.paused ? "Play scene ▷" : "Pause scene Ⅱ";
		}
		motionToggle.addEventListener("click", function () {
			if (!video.paused) { video.pause(); return; }
			if (!video.getAttribute("src")) video.src = "media/hero.mp4";
			video.play().catch(function () {
				motionToggle.textContent = "Preview unavailable";
				motionToggle.setAttribute("aria-pressed", "false");
			});
		});
		video.addEventListener("playing", function () { video.hidden = false; reflectPlayback(); });
		video.addEventListener("pause", reflectPlayback);
		if (motion.addEventListener) motion.addEventListener("change", function () { if (motion.matches) video.pause(); });
		document.addEventListener("visibilitychange", function () { if (document.hidden) video.pause(); });
		if ("IntersectionObserver" in window) {
			new IntersectionObserver(function (entries) {
				if (!entries[0].isIntersecting) video.pause();
			}).observe(video.parentElement);
		}
	}

	var downloads = Array.from(document.querySelectorAll(".dl"));
	if (!downloads.length) return;
	var ua = navigator.userAgent || "";
	var os = /Windows/i.test(ua) ? "windows" : (/Linux/i.test(ua) && !/Android/i.test(ua) ? "linux" : "");
	downloads.forEach(function (link) {
		if (link.dataset.os !== os) return;
		var tag = document.createElement("span");
		tag.className = "dl-you";
		tag.textContent = "This device";
		link.appendChild(tag);
	});
	function formatBytes(bytes) {
		if (!Number.isFinite(bytes) || bytes < 0) return "Size in manifest";
		var units = ["B", "KB", "MB", "GB"];
		var unit = 0;
		while (bytes >= 1024 && unit < units.length - 1) { bytes /= 1024; unit += 1; }
		return (unit === 0 ? bytes : bytes.toFixed(1)) + " " + units[unit];
	}
	fetch("downloads/manifest.json")
		.then(function (response) { return response.ok ? response.json() : null; })
		.then(function (manifest) {
			if (!manifest) return;
			var meta = document.getElementById("build-meta");
			if (meta && (manifest.commit || manifest.build_date)) {
				var stamp = document.createElement("span");
				stamp.className = "build-stamp";
				stamp.textContent = [manifest.commit ? "Commit " + manifest.commit : "", manifest.build_date || ""].filter(Boolean).join(" · ");
				meta.appendChild(stamp);
			}
			(manifest.files || []).forEach(function (file) {
				// Fixed relative download targets remain usable even if the fetch fails.
				var link = downloads.find(function (item) { return item.dataset.os === file.id; });
				if (link) link.querySelector("[data-bytes]").textContent = formatBytes(file.bytes);
			});
		})
		.catch(function () {});
})();
