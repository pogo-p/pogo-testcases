// want: exits

package main

import (
	"os"
	"os/signal"
	"syscall"
	"time"
)

var on bool

func try() (int, error) {
	f, err := os.Open("/a")
	if err != nil {
		return 0, err
	}
	f.Close()
	return 1, nil
}

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	<-sig
	for {
		if _, err := try(); err != nil {
			return
		}
		time.Sleep(time.Millisecond)
	}
}
