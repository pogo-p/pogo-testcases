// want: hangs

package main

import (
	"net"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	c := &http.Client{Timeout: time.Second}
	c.Get("http://127.0.0.1:1/")
	ln, _ := net.Listen("tcp", "127.0.0.1:0") // nobody accepts
	r, err := http.NewRequest("GET", "http://"+ln.Addr().String(), nil)
	if err != nil {
		return
	}
	<-sig
	http.DefaultTransport.RoundTrip(r)
}
