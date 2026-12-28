// want: exits

package main

import (
	"os"
	"os/signal"
	"syscall"
)

func ch() <-chan os.Signal {
	c := make(chan os.Signal, 1)
	signal.Notify(c, os.Interrupt, syscall.SIGTERM)
	return c
}
func main() { <-ch() }
