package handlers

import (
	"log"
	"sync"

	"github.com/gofiber/fiber/v2"
	"github.com/gofiber/websocket/v2"
)

// Client represents a connected websocket client
type Client struct {
	Conn *websocket.Conn
}

var (
	clients   = make(map[*Client]bool)
	clientsMu sync.Mutex
)

// WSHanlder handles websocket connections
func WSHandler(c *websocket.Conn) {
	client := &Client{Conn: c}

	// Register client
	clientsMu.Lock()
	clients[client] = true
	clientsMu.Unlock()

	log.Printf("🔌 Client connected: %s", c.RemoteAddr().String())

	defer func() {
		clientsMu.Lock()
		delete(clients, client)
		clientsMu.Unlock()
		c.Close()
		log.Printf("🔌 Client disconnected: %s", c.RemoteAddr().String())
	}()

	// Keep connection alive and wait for messages (optional)
	for {
		messageType, msg, err := c.ReadMessage()
		if err != nil {
			break
		}
		log.Printf("📩 Received message: %s (type %d)", string(msg), messageType)
	}
}

// BroadcastSync sends a message to all connected clients to sync data (Asynchronously)
func BroadcastSync(message string) {
	go func() {
		clientsMu.Lock()
		defer clientsMu.Unlock()

		for client := range clients {
			err := client.Conn.WriteMessage(websocket.TextMessage, []byte(message))
			if err != nil {
				log.Printf("❌ Error broadcasting to %s: %v", client.Conn.RemoteAddr().String(), err)
				client.Conn.Close()
				delete(clients, client)
			}
		}
	}()
}

// WSUpgradeMiddleware checks if the request is a websocket upgrade
func WSUpgradeMiddleware(c *fiber.Ctx) error {
	if websocket.IsWebSocketUpgrade(c) {
		c.Locals("allowed", true)
		return c.Next()
	}
	return fiber.ErrUpgradeRequired
}
