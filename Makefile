.PHONY: app install run npm test clean

app: ## Build "build/Skydive Window.app"
	scripts/bundle.sh

install: app ## Put it in the Applications folder, where the agent's account can open it too
	rm -rf "/Applications/Skydive Window.app"
	cp -R "build/Skydive Window.app" /Applications/

run: install ## Install and open it
	open "/Applications/Skydive Window.app"

npm: ## Build "build/skydive-window.tgz", the package for npm
	scripts/npm.sh

test: ## Run the tests (needs Xcode, not only the Command Line Tools)
	swift test

clean:
	rm -rf .build build
