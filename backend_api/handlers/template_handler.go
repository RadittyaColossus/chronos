package handlers

import (
	"backend_api/database"
	"backend_api/models"
	"time"

	"github.com/gofiber/fiber/v2"
	"github.com/google/uuid"
)

// GetAllTemplates returns all templates
func GetAllTemplates(c *fiber.Ctx) error {
	var templates []models.Template
	result := database.DB.Order("created_at desc").Find(&templates)
	if result.Error != nil {
		return c.Status(500).JSON(fiber.Map{"error": result.Error.Error()})
	}
	return c.JSON(templates)
}

// GetActiveTemplate returns the template with is_active = true (for Flutter)
func GetActiveTemplate(c *fiber.Ctx) error {
	var template models.Template
	result := database.DB.Where("is_active = ?", true).First(&template)
	if result.Error != nil {
		return c.Status(404).JSON(fiber.Map{
			"error":   "No active template found",
			"message": "Please set a template as active from the admin panel.",
		})
	}
	return c.JSON(template)
}

// GetTemplateByID returns a single template by ID
func GetTemplateByID(c *fiber.Ctx) error {
	id := c.Params("id")
	var template models.Template
	result := database.DB.First(&template, "id = ?", id)
	if result.Error != nil {
		return c.Status(404).JSON(fiber.Map{"error": "Template not found"})
	}
	return c.JSON(template)
}

// CreateTemplate creates a new template
func CreateTemplate(c *fiber.Ctx) error {
	template := new(models.Template)
	if err := c.BodyParser(template); err != nil {
		return c.Status(400).JSON(fiber.Map{"error": "Invalid request body", "detail": err.Error()})
	}

	// Generate UUID if not provided
	if template.ID == "" {
		template.ID = uuid.New().String()
	}

	template.CreatedAt = time.Now()
	template.UpdatedAt = time.Now()

	result := database.DB.Create(template)
	if result.Error != nil {
		return c.Status(500).JSON(fiber.Map{"error": result.Error.Error()})
	}

	// Notify all connected clients (Flutter & Panel) to refresh
	BroadcastSync("REFRESH_TEMPLATES")

	return c.Status(201).JSON(template)
}

// UpdateTemplate updates an existing template
func UpdateTemplate(c *fiber.Ctx) error {
	id := c.Params("id")

	var existing models.Template
	result := database.DB.First(&existing, "id = ?", id)
	if result.Error != nil {
		return c.Status(404).JSON(fiber.Map{"error": "Template not found"})
	}

	if err := c.BodyParser(&existing); err != nil {
		return c.Status(400).JSON(fiber.Map{"error": "Invalid request body", "detail": err.Error()})
	}

	existing.ID = id // Ensure ID doesn't change
	existing.UpdatedAt = time.Now()

	database.DB.Save(&existing)

	// Notify all connected clients (Flutter & Panel) to refresh
	BroadcastSync("REFRESH_TEMPLATES")

	return c.JSON(existing)
}

// SetActiveTemplate sets one template as active and deactivates all others
func SetActiveTemplate(c *fiber.Ctx) error {
	id := c.Params("id")

	// Check if template exists
	var template models.Template
	result := database.DB.First(&template, "id = ?", id)
	if result.Error != nil {
		return c.Status(404).JSON(fiber.Map{"error": "Template not found"})
	}

	// Deactivate all templates
	database.DB.Model(&models.Template{}).Where("1 = 1").Update("is_active", false)

	// Activate the selected one
	database.DB.Model(&template).Update("is_active", true)

	// Notify all connected clients (Flutter & Panel) to refresh
	BroadcastSync("REFRESH_TEMPLATES")

	return c.JSON(fiber.Map{
		"message":  "Template activated successfully",
		"template": template.Name,
	})
}

// DeleteTemplate deletes a template by ID
func DeleteTemplate(c *fiber.Ctx) error {
	id := c.Params("id")

	var template models.Template
	result := database.DB.First(&template, "id = ?", id)
	if result.Error != nil {
		return c.Status(404).JSON(fiber.Map{"error": "Template not found"})
	}

	database.DB.Delete(&template)

	// Notify all connected clients (Flutter & Panel) to refresh
	BroadcastSync("REFRESH_TEMPLATES")

	return c.JSON(fiber.Map{"message": "Template deleted successfully"})
}
