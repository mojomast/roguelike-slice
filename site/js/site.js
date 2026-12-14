(function () {
	document.documentElement.classList.add("js");
	var toggle = document.querySelector(".nav-toggle");
	var nav = document.getElementById("site-nav");
	if (toggle && nav) {
		toggle.addEventListener("click", function () {
			var open = toggle.getAttribute("aria-expanded") === "true";
			toggle.setAttribute("aria-expanded", open ? "false" : "true");
			nav.classList.toggle("is-open", !open);
		});
	}

	var motion = window.matchMedia("(prefers-reduced-motion: reduce)");
	function applyMotion() {
		document.body.classList.toggle("reduce-motion", motion.matches);
		if (motion.matches) {
			document.querySelectorAll(".hero-video").forEach(function (video) { video.pause(); });
		}
	}
	function mountHero() {
		if (motion.matches) return;
		var media = document.querySelector(".hero-media");
		if (!media || media.querySelector("video")) return;
		var video = document.createElement("video");
		video.className = "hero-video";
		video.muted = true;
		video.loop = true;
		video.playsInline = true;
		video.setAttribute("width", "1280");
		video.setAttribute("height", "720");
		video.innerHTML = '<source src="media/hero.webm" type="video/webm"><source src="media/hero.mp4" type="video/mp4">';
		media.appendChild(video);
		video.play().catch(function () {});
	}
	document.querySelectorAll("img[data-src]").forEach(function (img) {
		var show = function () {
			if (!img.getAttribute("src")) img.setAttribute("src", img.getAttribute("data-src"));
		};
		if (!("IntersectionObserver" in window)) { show(); return; }
		var watcher = new IntersectionObserver(function (entries) {
			entries.forEach(function (entry) {
				if (!entry.isIntersecting) return;
				show();
				watcher.unobserve(entry.target);
			});
		}, { rootMargin: "400px" });
		watcher.observe(img);
	});
	window.addEventListener("load", function () {
		document.body.classList.add("ready");
		// After the load event so the poster can paint before the loop starts.
		setTimeout(mountHero, 1600);
	});
	applyMotion();
	if (motion.addEventListener) motion.addEventListener("change", function () { applyMotion(); mountHero(); });

	var ua = navigator.userAgent || "";
	var os = /Windows/i.test(ua) ? "windows" : (/Linux/i.test(ua) && !/Android/i.test(ua) ? "linux" : "");
	document.querySelectorAll(".dl").forEach(function (link) {
		if (!os || link.getAttribute("data-os") !== os) return;
		link.classList.add("is-yours");
		var tag = document.createElement("span");
		tag.className = "dl-you";
		tag.textContent = "This device";
		link.appendChild(tag);
	});
	document.querySelectorAll(".reveal").forEach(function (section) {
		if (!("IntersectionObserver" in window) || motion.matches) {
			section.classList.add("is-in");
			return;
		}
		var watcher = new IntersectionObserver(function (entries) {
			entries.forEach(function (entry) {
				if (!entry.isIntersecting) return;
				section.classList.add("is-in");
				watcher.disconnect();
			});
		}, { threshold: 0.12 });
		watcher.observe(section);
	});

	function formatBytes(bytes) {
		if (!bytes && bytes !== 0) return "—";
		var units = ["B", "KB", "MB", "GB"];
		var size = bytes;
		var unit = 0;
		while (size >= 1024 && unit < units.length - 1) {
			size /= 1024;
			unit += 1;
		}
		return (unit === 0 ? size : size.toFixed(1)) + " " + units[unit];
	}

	fetch("downloads/manifest.json")
		.then(function (response) { return response.ok ? response.json() : null; })
		.then(function (manifest) {
			if (!manifest) return;
			var meta = document.getElementById("build-meta");
			if (meta && (manifest.commit || manifest.build_date)) {
				var bits = [];
				if (manifest.commit) bits.push("commit " + manifest.commit);
				if (manifest.build_date) bits.push(manifest.build_date);
				var line = document.createElement("span");
				line.className = "build-stamp";
				line.textContent = bits.join(" · ");
				meta.appendChild(document.createElement("br"));
				meta.appendChild(line);
			}
			(manifest.files || []).forEach(function (file) {
				var link = document.querySelector('.dl[data-os="' + file.id + '"]');
				if (!link) return;
				var slot = link.querySelector("[data-bytes]");
				if (slot) slot.textContent = formatBytes(file.bytes);
			});
		})
		.catch(function () {});
})();
