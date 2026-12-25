package PDL::ML::A2A::Server;

use 5.016;
use strict;
use warnings;
use Carp qw(croak);
use JSON::PP qw(decode_json);

our $VERSION = '0.002';

sub new {
    my ($class, %args) = @_;
    return bless {
        agent_card => $args{agent_card},
        handler    => $args{handler} // sub { my ($task) = @_; return { text => 'ok' }; },
        tasks      => {},
        next_id    => 1,
    }, $class;
}

sub agent_card { $_[0]->{agent_card} }

sub handle_message {
    my ($self, $msg) = @_;
    if (ref($msg) ne 'HASH') {
        my $err;
        {
            local $@;
            $msg = eval { decode_json($msg) };
            $err = $@;
        }
        return { jsonrpc => '2.0', id => undef, error => { code => -32700, message => '' . $err } }
            if $err || ref($msg) ne 'HASH';
    }
    my $id     = $msg->{id};
    my $method = $msg->{method} // '';
    my $params = $msg->{params} // {};

    if ($method eq 'tasks/send') {
        my $task_id = $params->{id} // ('task-' . $self->{next_id}++);
        my $task = {
            id       => $task_id,
            status   => { state => 'working' },
            message  => $params->{message} // {},
            artifacts => [],
        };
        $self->{tasks}{$task_id} = $task;

        my ($out, $err);
        {
            local $@;
            $out = eval { $self->{handler}->($task) };
            $err = $@;
        }
        if ($err) {
            $task->{status} = { state => 'failed', message => '' . $err };
        } else {
            my $text = ref($out) eq 'HASH' ? ($out->{text} // '') : ($out // '');
            push @{ $task->{artifacts} }, { parts => [ { type => 'text', text => $text } ] };
            $task->{status} = { state => 'completed' };
        }
        return { jsonrpc => '2.0', id => $id, result => $task };
    }

    if ($method eq 'tasks/get') {
        my $tid  = $params->{id} // '';
        my $task = $self->{tasks}{$tid};
        return $task
            ? { jsonrpc => '2.0', id => $id, result => $task }
            : { jsonrpc => '2.0', id => $id, error => { code => -32001, message => "Task not found: $tid" } };
    }

    if ($method eq 'tasks/cancel') {
        my $tid  = $params->{id} // '';
        my $task = $self->{tasks}{$tid};
        return { jsonrpc => '2.0', id => $id, error => { code => -32001, message => "Task not found: $tid" } }
            unless $task;
        my $st = $task->{status}{state} // '';
        if ($st eq 'completed' || $st eq 'failed') {
            return { jsonrpc => '2.0', id => $id, error => { code => -32002, message => "Task '$tid' is already $st" } };
        }
        $task->{status} = { state => 'canceled' };
        return { jsonrpc => '2.0', id => $id, result => $task };
    }

    return {
        jsonrpc => '2.0',
        id      => $id,
        error   => { code => -32601, message => "Method not found: $method" },
    };
}

1;

__END__

=head1 NAME

PDL::ML::A2A::Server - Task handling for an Agent-to-Agent server

=head1 DESCRIPTION

Turns Agent-to-Agent requests into calls to your code. It does no networking:
pass each request to L</handle_message> from a web server, or use
L<PDL::ML::A2A::Transport::GRPC>. Tasks are kept in memory.

=head1 METHODS

=head2 new

=for ref

Make a server around a handler.

=for usage

    my $server = PDL::ML::A2A::Server->new(
        agent_card => $card,
        handler    => sub { my ($task) = @_; return { text => 'done' } },
    );

The handler gets the task hashref, and returns either text or a hashref with a
C<text> key. If it dies, the task's state becomes C<failed>.

=head2 agent_card

=for ref

Return the agent card given to new.

=for usage

    my $card = $server->agent_card;

=head2 handle_message

=for ref

Handle one JSON-RPC request and return the response.

=for usage

    my $response = $server->handle_message($json_or_hashref);

Takes JSON text or a hashref, and returns a hashref. The methods are
C<tasks/send>, which runs the handler and returns when it has finished,
C<tasks/get>, and C<tasks/cancel>. A task is a hashref with C<id>, C<status>,
C<message>, and C<artifacts>. Errors are returned in the response's C<error>
key.

=head1 COPYRIGHT AND LICENSE

Copyright (c) 2026 by Google LLC. Same terms as Perl itself.

=cut
