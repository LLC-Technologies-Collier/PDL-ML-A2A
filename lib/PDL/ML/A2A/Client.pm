package PDL::ML::A2A::Client;

use 5.016;
use strict;
use warnings;
use Carp qw(croak);
use HTTP::Tiny;
use JSON::PP qw(encode_json decode_json);
use PDL::ML::A2A::AgentCard;

our $VERSION = '0.002';

sub new {
    my ($class, %args) = @_;
    croak 'base_url is required' unless defined $args{base_url} && length $args{base_url};
    (my $base = $args{base_url}) =~ s{/$}{};
    return bless {
        base_url => $base,
        http     => $args{http} // HTTP::Tiny->new(timeout => 30),
        next_id  => 1,
    }, $class;
}

sub fetch_agent_card {
    my ($self) = @_;
    my $res = $self->{http}->get($self->{base_url} . '/.well-known/agent.json');
    croak 'Failed to fetch AgentCard: ' . $res->{status} unless $res->{success};
    return PDL::ML::A2A::AgentCard->from_json($res->{content});
}

sub rpc {
    my ($self, $method, $params) = @_;
    my $req = {
        jsonrpc => '2.0',
        id      => $self->{next_id}++,
        method  => $method,
        params  => $params // {},
    };
    my $res = $self->{http}->post($self->{base_url} . '/', {
        headers => { 'Content-Type' => 'application/json' },
        content => encode_json($req),
    });
    croak 'A2A HTTP error: ' . $res->{status} unless $res->{success};
    my $data = decode_json($res->{content});
    croak 'A2A RPC error: ' . ($data->{error}{message} // 'unknown') if $data->{error};
    return $data->{result};
}

sub send_task   { my ($self, $params) = @_; return $self->rpc('tasks/send', $params); }
sub get_task    { my ($self, $id)     = @_; return $self->rpc('tasks/get', { id => $id }); }
sub cancel_task { my ($self, $id)     = @_; return $self->rpc('tasks/cancel', { id => $id }); }

1;

__END__

=head1 NAME

PDL::ML::A2A::Client - HTTP client for the Agent-to-Agent protocol

=head1 DESCRIPTION

Sends tasks to an agent as JSON-RPC 2.0 requests over HTTP. All the methods that
contact the server die if the request fails or the server returns an error.

=head1 METHODS

=head2 new

=for ref

Make a client for the agent at a base URL.

=for usage

    my $client = PDL::ML::A2A::Client->new(base_url => 'http://localhost:8080');

C<http> takes an object to use in place of L<HTTP::Tiny> with a 30-second
timeout. It needs C<get> and C<post> methods like those of L<HTTP::Tiny>.

=head2 fetch_agent_card

=for ref

Download the agent's card.

=for usage

    my $card = $client->fetch_agent_card;

Reads C</.well-known/agent.json> under the base URL, and returns a
L<PDL::ML::A2A::AgentCard>.

=head2 rpc

=for ref

Call any JSON-RPC method and return its result.

=for usage

    my $result = $client->rpc($method, \%params);

=head2 send_task

=for ref

Send a task to the agent.

=for usage

    my $task = $client->send_task({ id => 'task-1', message => \%message });

Returns the task as a hashref. See L<PDL::ML::A2A::Server/handle_message>.

=head2 get_task

=for ref

Look up a task by its ID.

=for usage

    my $task = $client->get_task($id);

=head2 cancel_task

=for ref

Ask the agent to cancel a task.

=for usage

    my $task = $client->cancel_task($id);

=head1 COPYRIGHT AND LICENSE

Copyright (c) 2026 by Google LLC. Same terms as Perl itself.

=cut
