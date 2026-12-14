(function () {
	var gallery = document.querySelector(".build-gallery");
	if (!gallery) return;
	var cards = Array.prototype.slice.call(gallery.querySelectorAll(".build-card"));
	var chips = Array.prototype.slice.call(document.querySelectorAll(".build-chip"));
	var status = document.getElementById("build-filter-status");
	var input = document.getElementById("manual-search");
	var dialog = document.getElementById("build-lightbox");
	var lightImg = document.getElementById("build-lightbox-img");
	var caption = document.getElementById("build-lightbox-caption");
	var active = "all";

	function searchHit(card) {
		if (!input) return true;
		var query = input.value.trim().toLowerCase();
		if (!query) return true;
		var section = card.closest(".manual-section");
		var heading = section ? section.querySelector("h2") : null;
		if (heading && heading.textContent.toLowerCase().indexOf(query) !== -1) return true;
		return (card.getAttribute("data-search") || "").indexOf(query) !== -1;
	}

	function apply() {
		var shown = 0;
		cards.forEach(function (card) {
			var keys = (card.getAttribute("data-filters") || "").split(/\s+/);
			var chipHit = active === "all" || keys.indexOf(active) !== -1;
			var visible = chipHit && searchHit(card);
			card.hidden = !visible;
			if (visible) shown += 1;
		});
		if (status) {
			status.textContent = active === "all" && (!input || !input.value.trim())
				? ""
				: shown + (shown === 1 ? " build" : " builds");
		}
	}

	chips.forEach(function (chip) {
		chip.addEventListener("click", function () {
			active = chip.getAttribute("data-filter") || "all";
			chips.forEach(function (other) {
				other.setAttribute("aria-pressed", other === chip ? "true" : "false");
			});
			apply();
		});
	});

	if (input) {
		input.addEventListener("input", apply);
		input.addEventListener("search", apply);
	}

	gallery.addEventListener("click", function (event) {
		var link = event.target.closest(".build-shot");
		if (!link || !dialog || !lightImg) return;
		event.preventDefault();
		var img = link.querySelector("img");
		if (!img) return;
		lightImg.src = img.currentSrc || img.getAttribute("src") || link.getAttribute("href");
		lightImg.alt = img.alt || "";
		if (caption) caption.textContent = img.alt || "";
		if (typeof dialog.showModal === "function") dialog.showModal();
	});

	if (dialog) {
		var closer = dialog.querySelector(".build-close");
		if (closer) closer.addEventListener("click", function () { dialog.close(); });
		dialog.addEventListener("click", function (event) {
			if (event.target === dialog) dialog.close();
		});
	}
})();
