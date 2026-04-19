package main

import (
	"backend_api/database"
	"backend_api/handlers"
	"backend_api/models"
	"log"

	"github.com/gofiber/fiber/v2"
	"github.com/gofiber/fiber/v2/middleware/cors"
	"github.com/gofiber/fiber/v2/middleware/logger"
	"github.com/gofiber/websocket/v2"
)

func main() {
	// Connect to SQLite
	database.Connect()

	// Auto migrate the schema
	database.DB.AutoMigrate(&models.Template{}, &models.Diagnostic{})
	log.Println("✅ Database migrated successfully")

	// Seed default templates if table is empty
	seedDefaults()

	app := fiber.New(fiber.Config{
		BodyLimit: 50 * 1024 * 1024, // 50MB for logo uploads (base64)
	})

	// Middleware
	app.Use(logger.New())
	app.Use(cors.New(cors.Config{
		AllowOrigins: "*",
		AllowHeaders: "Origin, Content-Type, Accept, ngrok-skip-browser-warning",
		AllowMethods: "GET, POST, PUT, PATCH, DELETE",
	}))

	// API Routes
	api := app.Group("/api")

	// WebSocket Route
	app.Get("/ws", handlers.WSUpgradeMiddleware, websocket.New(handlers.WSHandler))

	// Health check
	api.Get("/health", func(c *fiber.Ctx) error {
		return c.JSON(fiber.Map{
			"status":  "ok",
			"message": "Chronos API is running 🚀",
		})
	})

	// Template CRUD
	api.Get("/templates", handlers.GetAllTemplates)
	api.Get("/templates/active", handlers.GetActiveTemplate)
	api.Get("/templates/:id", handlers.GetTemplateByID)
	api.Post("/templates", handlers.CreateTemplate)
	api.Put("/templates/:id", handlers.UpdateTemplate)
	api.Patch("/templates/:id/activate", handlers.SetActiveTemplate)
	api.Delete("/templates/:id", handlers.DeleteTemplate)

	// Diagnostic Routes
	api.Post("/diagnostics", handlers.CreateDiagnostic)
	api.Get("/diagnostics", handlers.GetAllDiagnostics)

	log.Println("🚀 Chronos API running on http://localhost:3000")
	log.Fatal(app.Listen(":3000"))
}

func seedDefaults() {
	var count int64
	database.DB.Model(&models.Template{}).Count(&count)
	if count > 0 {
		log.Printf("📦 Found %d existing templates, skipping seed.\n", count)
		return
	}

	defaults := []models.Template{
		{
			ID: "1", Name: "Modern Blue", IsActive: true,
			BoxColor: "#1C1C1E", AccentColor: "#3B82F6", TextColor: "#FFFFFF", PicColor: "#FFD700",
			BoxOpacity: 0.95,
			ShowMap: true, ShowLogo: true, ShowTimestamp: true, ShowAddress: true, ShowCoordinates: true, ShowPIC: true, ShowVideoWatermark: true,
			HeaderPosJSON: `{"x":16,"y":420,"rotation":0}`,
			BodyPosJSON: `{"x":16,"y":470,"rotation":0}`,
			CustomTextsJSON: `[]`,
		},
		{
			ID: "2", Name: "Clean White", IsActive: false,
			BoxColor: "#FFFFFF", AccentColor: "#10B981", TextColor: "#000000", PicColor: "#059669",
			BoxOpacity: 1.0,
			ShowMap: false, ShowLogo: true, ShowTimestamp: true, ShowAddress: true, ShowCoordinates: true, ShowPIC: true, ShowVideoWatermark: false,
			HeaderPosJSON: `{"x":16,"y":420,"rotation":0}`,
			BodyPosJSON: `{"x":16,"y":470,"rotation":0}`,
			CustomTextsJSON: `[]`,
		},
		{
			ID: "3", Name: "Minimal Dark", IsActive: false,
			BoxColor: "#000000", AccentColor: "#F59E0B", TextColor: "#FFFFFF", PicColor: "#FFD700",
			BoxOpacity: 0.95,
			ShowMap: true, ShowLogo: true, ShowTimestamp: true, ShowAddress: false, ShowCoordinates: true, ShowPIC: true, ShowVideoWatermark: true,
			HeaderPosJSON: `{"x":16,"y":420,"rotation":0}`,
			BodyPosJSON: `{"x":16,"y":470,"rotation":0}`,
			CustomTextsJSON: `[]`,
		},
	}

	for _, tpl := range defaults {
		database.DB.Create(&tpl)
	}
	log.Println("🌱 Seeded 3 default templates")
}
