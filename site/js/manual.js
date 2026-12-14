(function () {
	var input = document.getElementById("manual-search");
	var status = document.getElementById("search-status");
	if (!input) return;
	var sections = Array.prototype.slice.call(document.querySelectorAll(".manual-section"));

	function apply() {
		var query = input.value.trim().toLowerCase();
		var shown = 0;
		sections.forEach(function (section) {
			var rows = Array.prototype.slice.call(section.querySelectorAll("tbody tr, .build-card"));
			var heading = section.querySelector("h2");
			var headText = heading ? heading.textContent.toLowerCase() : "";
			var sectionHit = !query || headText.indexOf(query) !== -1;
			var rowHits = 0;
			rows.forEach(function (row) {
				var hit = sectionHit || !query || (row.getAttribute("data-search") || "").indexOf(query) !== -1;
				row.hidden = !hit;
				if (hit) rowHits += 1;
			});
			var visible = !query || sectionHit || rowHits > 0;
			section.hidden = !visible;
			if (visible) shown += 1;
		});
		if (status) {
			status.textContent = query ? shown + (shown === 1 ? " section" : " sections") : "";
		}
	}

	input.addEventListener("input", apply);
	input.addEventListener("search", apply);
})();
