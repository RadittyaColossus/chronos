package handlers

import (
	"backend_api/database"
	"backend_api/models"
	"github.com/gofiber/fiber/v2"
)

// CreateDiagnostic handles saving a new diagnostic report
func CreateDiagnostic(c *fiber.Ctx) error {
	diagnostic := new(models.Diagnostic)

	if err := c.BodyParser(diagnostic); err != nil {
		return c.Status(fiber.StatusBadRequest).JSON(fiber.Map{
			"error": "Cannot parse JSON",
		})
	}

	// Save to database
	if err := database.DB.Create(&diagnostic).Error; err != nil {
		return c.Status(fiber.StatusInternalServerError).JSON(fiber.Map{
			"error": "Could not save diagnostic",
		})
	}

	return c.Status(fiber.StatusCreated).JSON(diagnostic)
}

// GetAllDiagnostics returns all diagnostic reports
func GetAllDiagnostics(c *fiber.Ctx) error {
	var diagnostics []models.Diagnostic
	database.DB.Order("created_at desc").Find(&diagnostics)
	return c.JSON(diagnostics)
}
