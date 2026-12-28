// want: hangs

package main

import (
	"context"
	"io"
	"net"
	"os/signal"
	"syscall"
)

type zero struct{}

func (zero) Read([]byte) (int, error) { return 0, nil }
func count(r io.Reader) error         { b := make([]byte, 8); _, err := r.Read(b); return err }
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	var z io.Reader = zero{}
	_ = z
	ln, _ := net.Listen("tcp", "127.0.0.1:0")
	c, _ := net.Dial("tcp", ln.Addr().String())
	<-ctx.Done()
	count(c)
}
