(function () {
	"use strict";
	var input = document.getElementById("manual-search");
	if (!input) return;
	var tools = document.querySelector(".manual-tools");
	var status = document.getElementById("search-status");
	var layout = document.querySelector(".manual-layout");
	var empty = document.querySelector(".search-empty");
	var sections = Array.from(document.querySelectorAll(".manual-section"));
	var navLinks = Array.from(document.querySelectorAll(".manual-nav a"));
	tools.hidden = false;

	function apply() {
		var query = input.value.trim().toLowerCase();
		var terms = query.split(/\s+/).filter(Boolean);
		var selected = document.querySelector('.build-chip[aria-pressed="true"]');
		var filter = selected ? selected.dataset.filter : "all";
		var filterLabel = selected ? selected.textContent.trim() : "All";
		var shown = 0;
		function matches(text) { return terms.every(function (term) { return text.toLowerCase().includes(term); }); }
		sections.forEach(function (section, index) {
			var prose = Array.from(section.children).filter(function (child) { return child.matches("h2, p"); });
			var sectionHit = matches(prose.map(function (child) { return child.textContent; }).join(" "));
			var hits = 0;
			section.querySelectorAll("tbody tr").forEach(function (row) {
				row.hidden = !(sectionHit || matches(row.dataset.search || ""));
				if (!row.hidden) hits += 1;
			});
			section.querySelectorAll(".table-scroll").forEach(function (table) {
				table.hidden = !Array.from(table.querySelectorAll("tbody tr")).some(function (row) { return !row.hidden; });
			});
			var buildCount = 0;
			section.querySelectorAll(".build-card").forEach(function (card) {
				var filterHit = filter === "all" || (card.dataset.filters || "").split(/\s+/).includes(filter);
				card.hidden = !(filterHit && (sectionHit || matches(card.dataset.search || "")));
				if (!card.hidden) { hits += 1; buildCount += 1; }
			});
			var buildStatus = section.querySelector("#build-filter-status");
			if (buildStatus) buildStatus.textContent = buildCount + (buildCount === 1 ? " build" : " builds") + " shown · Category: " + filterLabel;
			var hasResults = !query || sectionHit || hits > 0;
			// An applied category stays reachable even when it excludes every match.
			section.hidden = !hasResults && !(buildStatus && filter !== "all");
			if (navLinks[index]) navLinks[index].hidden = section.hidden;
			if (hasResults) shown += 1;
		});
		status.textContent = query ? shown + (shown === 1 ? " section" : " sections") + ' matching “' + input.value.trim() + '”' : sections.length + " sections · Search names, controls, and descriptions.";
		if (filter !== "all") status.textContent += " · Build category: " + filterLabel;
		layout.hidden = shown === 0 && filter === "all";
		empty.hidden = shown !== 0;
	}
	function clear() { input.value = ""; apply(); input.focus(); }
	document.getElementById("search-clear").addEventListener("click", clear);
	document.getElementById("search-reset").addEventListener("click", function () {
		document.querySelectorAll(".build-chip").forEach(function (chip) {
			chip.setAttribute("aria-pressed", String(chip.dataset.filter === "all"));
		});
		clear();
	});
	input.addEventListener("input", apply);
	input.addEventListener("search", apply);
	document.addEventListener("manual:filter", apply);
	window.addEventListener("hashchange", function () {
		var target = sections.find(function (section) { return "#" + section.id === window.location.hash; });
		if (target && target.hidden) { input.value = ""; apply(); target.scrollIntoView(); }
	});
	apply();
})();
