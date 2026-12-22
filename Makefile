.PHONY: app run test clean

app: ## Build "build/Skydive Window.app"
	scripts/bundle.sh

run: app ## Build and open it
	open "build/Skydive Window.app"

test: ## Run the tests (needs Xcode, not only the Command Line Tools)
	swift test

clean:
	rm -rf .build build
