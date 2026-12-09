package main

import (
	"log"
	"mime"
	"os"

	"ganigeorgiev.com/pocketbase/pocketbase"
	"ganigeorgiev.com/pocketbase/pocketbase/apis"
	"ganigeorgiev.com/pocketbase/pocketbase/core"
)

func main() {
	// Go doesn't know this one by default; browsers expect it for PWAs.
	_ = mime.AddExtensionType(".webmanifest", "application/manifest+json")

	app := pocketbase.New()

	app.OnServe().BindFunc(func(se *core.ServeEvent) error {
		// serves static files from the provided public dir (if exists),
		// falling back to index.html for client-side routes
		se.Router.GET("/{path...}", apis.Static(os.DirFS("./tmp/pb_public"), true))

		return se.Next()
	})

	if err := app.Start(); err != nil {
		log.Fatal(err)
	}
}
