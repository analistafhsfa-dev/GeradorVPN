# ============================================================
# GERADOR DE SOLICITACAO VPN 1.6
# Necessario PowerShell 5.1
# Interface branca, campos individuais e validacao
# ============================================================
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase
# ------------------------------------------------------------
# FUNCOES
# ------------------------------------------------------------
#Remove a acentuacao
function Remove-Accents {
    param([string]$Texto)
    if ([string]::IsNullOrWhiteSpace($Texto)) { return '' }
    $normalizado = $Texto.Normalize([Text.NormalizationForm]::FormD)
    $builder = New-Object Text.StringBuilder
    foreach ($caractere in $normalizado.ToCharArray()) {
        $categoria = [Globalization.CharUnicodeInfo]::GetUnicodeCategory($caractere)
        if ($categoria -ne [Globalization.UnicodeCategory]::NonSpacingMark) {
            [void]$builder.Append($caractere)
        }
    }
    return $builder.ToString().Normalize([Text.NormalizationForm]::FormC)
}
# Geração de usuario
function New-VpnUsername {
    param([string]$Nome)
    $partes = (Remove-Accents $Nome.Trim().ToLower()) -split '\s+' |
        Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
    if ($partes.Count -eq 1) { return $partes[0] }
    return "$($partes[0]).$($partes[-1])"
}
# Geração de Senha aleatoria
function New-VpnPassword {
    $numeros = -join (1..4 | ForEach-Object { Get-Random -Minimum 0 -Maximum 10 })
    $especiais = @('!', '#', '%', '$', '&', '*', '+', '=')
    $especial = Get-Random -InputObject $especiais
    return "Fhsfa@$numeros$especial"
}
# Valida somente letras e espaços
function Test-Letras {
    param([string]$Valor)
    return ($Valor -match '^\p{L}+(?:\s+\p{L}+)*$')
}
# Formatacao do CPF
function Format-CPF {
    param([string]$Valor)
    $digitos = $Valor -replace '[^0-9]', ''
    if ($digitos.Length -ne 11) {
        throw 'O CPF deve conter exatamente 11 numeros. Sao aceitos pontos, tracos ou somente numeros.'
    }
    return '{0}.{1}.{2}-{3}' -f $digitos.Substring(0,3), $digitos.Substring(3,3), $digitos.Substring(6,3), $digitos.Substring(9,2)
}
# Valida horario para gerar saudacao para email padronizado
function Get-Saudacao {
    $hora = (Get-Date).Hour
    if ($hora -ge 7 -and $hora -lt 12) { return 'Bom dia' }
    return 'Boa tarde'
}
# Converter os dados
function ConvertTo-VpnRequest {
    param(
        [string]$Nome,
        [string]$Cargo,
        [string]$OS,
        [string]$CPF,
        [string]$Email,
        [string]$UsuarioTS
    )
    $erros = @()
    $Nome = ($Nome -replace '\s+', ' ').Trim()
    $Cargo = ($Cargo -replace '\s+', ' ').Trim()
    $OS = $OS.Trim()
    $Email = $Email.Trim()
    $UsuarioTS = $UsuarioTS.Trim()
    if (-not (Test-Letras $Nome)) { $erros += 'Nome: informe somente letras e espacos.' }
    if (-not (Test-Letras $Cargo)) { $erros += 'Cargo: informe somente letras e espacos.' }
    if ([string]::IsNullOrWhiteSpace($CPF)) {
        $erros += 'CPF: campo obrigatorio.'
    } elseif (($CPF -replace '[^0-9]', '').Length -ne 11 -or $CPF -notmatch '^[0-9.\-]+$') {
        $erros += 'CPF: informe 11 numeros, com pontos/tracos ou sem separadores.'
    }
    if (-not [string]::IsNullOrWhiteSpace($OS) -and $OS -notmatch '^\d{6}$') {
        $erros += 'OS: informe exatamente 6 numeros. O campo e opcional.'
    }
    if ($Email -notmatch '^[^@\s]+@[^@\s]+\.[^@\s]+$') {
        $erros += 'E-mail: informe um endereco valido, com @ entre usuario e dominio.'
    }
    if ([string]::IsNullOrWhiteSpace($UsuarioTS)) {
        $erros += 'Usuario TS: informe o nome que sera usado apos fhsfaucc\.'
    } elseif ($UsuarioTS -notmatch '^[a-zA-Z0-9._-]+$') {
        $erros += 'Usuario TS: use somente letras, numeros, ponto, hifen ou underline.'
    }
    if ($erros.Count -gt 0) { throw ($erros -join "`n") }
    $CPFFormatado = Format-CPF $CPF
    $Senha = New-VpnPassword
    $UsuarioVPN = New-VpnUsername $Nome
    $PrimeiroNome = ($Nome -split '\s+')[0]
    $Saudacao = Get-Saudacao
    $Resumo = @"
Cargo: $Cargo
Nome: $Nome
CPF: $CPFFormatado
OS: $OS
Senha: $Senha
"@

    $Resultado = @"
$Saudacao, $PrimeiroNome!

Seguem, em anexo, os dois tutoriais e o link com os arquivos necessários para a instalação da VPN.
Para baixar o arquivo de instalação e configuração da VPN, acesse o link disponibilizado no Google Drive:

Link: 

As credenciais para acesso a VPN e a área de trabalho remota são:

- VPN
    Usuário: $UsuarioVPN
    Senha: $Senha

- Área de trabalho remota
    Usuário: fhsfaucc\$UsuarioTS
    Senha: $Senha

"@
    return [PSCustomObject]@{
        Cargo = $Cargo
        Nome = $Nome
        CPF = $CPFFormatado
        OS = $OS
        Email = $Email
        UsuarioTS = $UsuarioTS
        UsuarioVPN = $UsuarioVPN
        Senha = $Senha
        Resumo = $Resumo
        Resultado = $Resultado
    }
}
# ------------------------------------------------------------
# XAML - INTERFACE BRANCA COM DETALHES CINZA
# ------------------------------------------------------------
[xml]$Xaml = @'
<Window
    xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
    xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
    Title="Gerador de Solicitacao VPN"
    Width="1000" Height="700" MinWidth="1000" MinHeight="700" MaxWidth="1200" MaxHeight="900"
    WindowStartupLocation="CenterScreen"
    Background="#F3F4F6"
    FontFamily="Segoe UI"
    Foreground="#252A31">

    <Window.Resources>
        <Style x:Key="LabelStyle" TargetType="TextBlock">
            <Setter Property="Foreground" Value="#454B54"/>
            <Setter Property="FontSize" Value="12"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Margin" Value="0,8,0,4"/>
        </Style>
        <Style x:Key="InputStyle" TargetType="TextBox">
            <Setter Property="Height" Value="34"/>
            <Setter Property="Padding" Value="9,6"/>
            <Setter Property="FontSize" Value="13"/>
            <Setter Property="Background" Value="#FFFFFF"/>
            <Setter Property="Foreground" Value="#252A31"/>
            <Setter Property="BorderBrush" Value="#D1D5DB"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="VerticalContentAlignment" Value="Center"/>
        </Style>
		<Style x:Key="ActionButton" TargetType="Button">
			<Setter Property="Background" Value="#2563EB"/>
			<Setter Property="Foreground" Value="#FFFFFF"/>
			<Setter Property="BorderThickness" Value="0"/>
			<Setter Property="Padding" Value="12,9"/>
			<Setter Property="FontSize" Value="12"/>
			<Setter Property="FontWeight" Value="SemiBold"/>
			<Setter Property="Cursor" Value="Hand"/>
			<Setter Property="Template">
				<Setter.Value>
					<ControlTemplate TargetType="Button">
						<Border Background="{TemplateBinding Background}"
								CornerRadius="8"
								Padding="{TemplateBinding Padding}">
							<ContentPresenter
								HorizontalAlignment="Center"
								VerticalAlignment="Center"/>
						</Border>
					</ControlTemplate>
				</Setter.Value>
			</Setter>
		</Style>
        
    </Window.Resources>

    <Grid Margin="18">
        <Grid.RowDefinitions>
            <RowDefinition Height="62"/>
            <RowDefinition Height="*"/>
            <RowDefinition Height="38"/>
        </Grid.RowDefinitions>

        <Border Grid.Row="0" Background="#FFFFFF" BorderBrush="#DDE1E6"
                BorderThickness="1" CornerRadius="8" Margin="0,0,0,12">
            <Grid>
                <TextBlock FontSize="21"
						   FontFamily="Bahnschrift"
						   VerticalAlignment="Center"
						   Margin="18,0">

					<Hyperlink NavigateUri="https://drive.google.com/drive/folders/1LL9HjGlcxoOjgQwFAPm5EatsxZ74fzwV?hl=pt-br"
							   Foreground="#252A31"
							   TextDecorations="{x:Null}">
						🔐 Gerador de Solicitação VPN
					</Hyperlink>
				</TextBlock>
                <TextBlock Text="Desenv. Guilherme Augusto | v1.6" Foreground="#7A828D"
                           FontSize="10" HorizontalAlignment="Right"
                           VerticalAlignment="Center" Margin="0,0,18,0"/>
            </Grid>
        </Border>

        <Grid Grid.Row="1">
            <Grid.ColumnDefinitions>
                <ColumnDefinition Width="0.92*"/>
                <ColumnDefinition Width="1.08*"/>
            </Grid.ColumnDefinitions>

            <!-- COLUNA ESQUERDA: CAMPOS DE PREENCHIMENTO -->
            <Border Grid.Column="0" Background="#FFFFFF" BorderBrush="#DDE1E6"
                    BorderThickness="1" CornerRadius="8" Padding="16" Margin="0,0,7,0">
                <Grid>
                    <Grid.RowDefinitions>
                        <RowDefinition Height="34"/>
                        <RowDefinition Height="*"/>
                        <RowDefinition Height="Auto"/>
                    </Grid.RowDefinitions>

                    <TextBlock Grid.Row="0" Text="Dados da VPN"
                               FontSize="16" FontWeight="SemiBold"/>

                    <ScrollViewer Grid.Row="1" VerticalScrollBarVisibility="Auto">
                        <StackPanel>
                            <TextBlock Text="Nome *" Style="{StaticResource LabelStyle}"/>
                            <TextBox x:Name="TxtNome" Style="{StaticResource InputStyle}"/>
                            <TextBlock Text="Cargo *" Style="{StaticResource LabelStyle}"/>
                            <TextBox x:Name="TxtCargo" Style="{StaticResource InputStyle}"/>
							<TextBlock Text="CPF *" Style="{StaticResource LabelStyle}"/>
                            <TextBox x:Name="TxtCPF" Style="{StaticResource InputStyle}" MaxLength="14"/>
							<TextBlock Text="Nome de usuário TS *" Style="{StaticResource LabelStyle}"/>
                            <TextBox x:Name="TxtUsuarioTS" Style="{StaticResource InputStyle}"/>
                            <TextBlock Text="Ordem de serviço (OS)" Style="{StaticResource LabelStyle}"/>							
                            <TextBox x:Name="TxtOS" Style="{StaticResource InputStyle}" MaxLength="6"/>
                            <TextBlock Text="E-mail" Style="{StaticResource LabelStyle}"/>
                            <TextBox x:Name="TxtEmail" Style="{StaticResource InputStyle}"/>                            
                        </StackPanel>
                    </ScrollViewer>

                    <Button x:Name="BtnGerar" Grid.Row="2" Content="GERAR SOLICITAÇÃO"
                            Style="{StaticResource ActionButton}" Margin="0,12,0,0"/>
                </Grid>
            </Border>

            <!-- COLUNA DIREITA: TEXTO DA SOLICITACAO E RESUMO -->
            <Border Grid.Column="1" Background="#FFFFFF" BorderBrush="#DDE1E6"
                    BorderThickness="1" CornerRadius="8" Padding="16" Margin="7,0,0,0">
                <Grid>
                    <Grid.RowDefinitions>
                        <RowDefinition Height="34"/>
                        <RowDefinition Height="1.55*"/>
                        <RowDefinition Height="Auto"/>
                        <RowDefinition Height="52"/>
                    </Grid.RowDefinitions>

                    <TextBlock Grid.Row="0" Text="Dados para adicionar no envio de e-mail"
                               FontSize="16" FontWeight="SemiBold"/>

                    <TextBox x:Name="TxtResultado" Grid.Row="1"
                             IsReadOnly="True" AcceptsReturn="True"
							 Text="Aguardando dados..."
                             TextWrapping="Wrap" VerticalScrollBarVisibility="Auto"
                             Background="#FAFAFB" Foreground="#303640"
                             BorderBrush="#DDE1E6" BorderThickness="1"
                             Padding="12" FontSize="13" Margin="0,0,0,12"/>

                    <Border Grid.Row="2" Background="#F7F8FA" BorderBrush="#DDE1E6"
                            BorderThickness="1" CornerRadius="6" Padding="12"
                            Margin="0,0,0,4">
                        
						<Grid>
                            <Grid.RowDefinitions>
                                <RowDefinition Height="Auto"/>
                                <RowDefinition Height="Auto"/>
                        </Grid.RowDefinitions>
						
                            <TextBlock Grid.Row="0" Text="Dados para adicionar ao perfil do Firewall"
                                       FontWeight="SemiBold" FontSize="15" Margin="0,0,0,8"/>
									   
                            <TextBox x:Name="TxtResumo" Grid.Row="1" IsReadOnly="True"
                                     Text="Aguardando dados..."
                                     Background="#F7F8FA" BorderThickness="0"
                                     Foreground="#303640" FontFamily="Consolas"
                                     FontSize="13" TextWrapping="Wrap"
                                     AcceptsReturn="True" MinHeight="104"
                                     VerticalScrollBarVisibility="Auto"/>
                        </Grid>
                    </Border>

                    <Button x:Name="BtnCopiar" Grid.Row="3"
                            Content="ENVIO DO E-MAIL"
                            Style="{StaticResource ActionButton}"
							Background="#198754"
							Foreground="#FFFFFF"
							BorderBrush="#FFFFFF"
                            HorizontalAlignment="Right" Width="210"
                            VerticalAlignment="Center"/>
					<Button x:Name="BtnCopiarE" Grid.Row="3"
                            Content="COPIA PERFIL DO FIREWALL"
                            Style="{StaticResource ActionButton}"
                            HorizontalAlignment="Left" Width="210"
                            VerticalAlignment="Center"/>
                </Grid>
            </Border>
        </Grid>

        <Border Grid.Row="2" Background="#FFFFFF" BorderBrush="#DDE1E6"
                BorderThickness="1" CornerRadius="6" Margin="0,10,0,0">
            <TextBlock x:Name="TxtStatus" Text="Status: Aguardando preenchimento."
                       Foreground="#68717D" VerticalAlignment="Center" Margin="12,0"
                       FontSize="11"/>
        </Border>
    </Grid>
</Window>
'@
$Reader = New-Object System.Xml.XmlNodeReader $Xaml
$Window = [Windows.Markup.XamlReader]::Load($Reader)
# ------------------------------------------------------------
# CONTROLES
# ------------------------------------------------------------
$TxtNome = $Window.FindName('TxtNome')
$TxtCargo = $Window.FindName('TxtCargo')
$TxtOS = $Window.FindName('TxtOS')
$TxtCPF = $Window.FindName('TxtCPF')
$TxtEmail = $Window.FindName('TxtEmail')
$TxtUsuarioTS = $Window.FindName('TxtUsuarioTS')
$TxtResumo = $Window.FindName('TxtResumo')
$TxtResultado = $Window.FindName('TxtResultado')
$TxtResultadoE = $Window.FindName('TxtResumo')
$TxtStatus = $Window.FindName('TxtStatus')
$BtnGerar = $Window.FindName('BtnGerar')
$BtnCopiar = $Window.FindName('BtnCopiar')
$BtnCopiarE = $Window.FindName('BtnCopiarE')
# Abrir hyperlink no navegador padrão
$Window.AddHandler(
    [System.Windows.Documents.Hyperlink]::RequestNavigateEvent,
    [System.Windows.Navigation.RequestNavigateEventHandler]{
        param($sender, $e)
        Start-Process $e.Uri.AbsoluteUri
        $e.Handled = $true
    }
)
# ------------------------------------------------------------
# RESTRICOES DE DIGITACAO
# ------------------------------------------------------------
$somenteLetras = {
    param($sender, $e)
    $e.Handled = ($e.Text -notmatch '^[\p{L} ]+$')
}
$TxtNome.Add_PreviewTextInput($somenteLetras)
$TxtCargo.Add_PreviewTextInput($somenteLetras)
$TxtOS.Add_PreviewTextInput({
    param($sender, $e)
    $e.Handled = ($e.Text -notmatch '^\d+$' -or ($sender.Text.Length + $e.Text.Length -gt 6))
})
$TxtCPF.Add_PreviewTextInput({
    param($sender, $e)
    $e.Handled = ($e.Text -notmatch '^[0-9.-]+$')
})
# ------------------------------------------------------------
# GERAR
# ------------------------------------------------------------
$BtnGerar.Add_Click({
    try {
        $TxtStatus.Text = 'Status: Validando dados...'
        $dados = ConvertTo-VpnRequest `
            -Nome $TxtNome.Text `
            -Cargo $TxtCargo.Text `
            -OS $TxtOS.Text `
            -CPF $TxtCPF.Text `
            -Email $TxtEmail.Text `
            -UsuarioTS $TxtUsuarioTS.Text
        $TxtResumo.Text = $dados.Resumo
        $TxtResultado.Text = $dados.Resultado
        $TxtStatus.Text = "Status: Solicitacao gerada. Usuario VPN: $($dados.UsuarioVPN)."
    }
    catch {
        $TxtResumo.Text = "Cargo:`nNome:`nCPF:`nOS:`nSenha:"
        $TxtResultado.Clear()
        $TxtStatus.Text = 'Status: Verifique os dados informados.'
        [System.Windows.MessageBox]::Show(
            $_.Exception.Message,
            'Dados invalidos',
            [System.Windows.MessageBoxButton]::OK,
            [System.Windows.MessageBoxImage]::Warning
        ) | Out-Null
    }
})
# ------------------------------------------------------------
# COPIAR TEXTO E ABRIR NOVO EMAIL NO OUTLOOK
# ------------------------------------------------------------
$BtnCopiar.Add_Click({
    if ([string]::IsNullOrWhiteSpace($TxtResultado.Text) -or
        $TxtResultado.Text -eq 'Aguardando dados...') {
        [System.Windows.MessageBox]::Show(
            "Gere a solicitação antes de abrir o e-mail.",
            "Atenção"
        )
        return
    }
    if ([string]::IsNullOrWhiteSpace($TxtEmail.Text)) {
        [System.Windows.MessageBox]::Show(
            "Informe o e-mail do destinatário.",
            "Atenção"
        )
        return
    }
    try {
        # Copia o texto para a área de transferência
        [Windows.Clipboard]::SetText($TxtResultado.Text)
        # Abre o Outlook
        $Outlook = New-Object -ComObject Outlook.Application
        # Cria a mensagem
        $Email = $Outlook.CreateItem(0)
        # Define os destinatários
        $Email.To = $TxtEmail.Text.Trim()
        # Define as cópias
        $Email.CC = "gestaoti@saofrancisco.org.br; gestaorh@saofrancisco.org.br"
        # Define o assunto
        $Email.Subject = "Acesso VPN"
        # Abre a mensagem para o Outlook carregar a assinatura
		# Define os arquivos que serão anexados
		$Anexo1 = "C:\Users\guilherme\Desktop\Tripla Suportes\VPN Arquivos\passo 1 - Instalação do cliente VPN.pdf"
		$Anexo2 = "C:\Users\guilherme\Desktop\Tripla Suportes\VPN Arquivos\passo 2 - Acesso a Conexão de Área de Trabalho Remota.pdf"
		# Verifica se os arquivos existem
		if (!(Test-Path $Anexo1)) {
			throw "Arquivo não encontrado: $Anexo1"
		}
		if (!(Test-Path $Anexo2)) {
			throw "Arquivo não encontrado: $Anexo2"
		}
		# Adiciona os anexos
		$Email.Attachments.Add($Anexo1) | Out-Null
		$Email.Attachments.Add($Anexo2) | Out-Null
        $Email.Display()
        # Aguarda a inicialização do editor
        Start-Sleep -Milliseconds 400
        # Obtém o editor de mensagens do Outlook
        $WordDoc = $Email.GetInspector.WordEditor
        # Insere o texto antes da assinatura
        $WordDoc.Range(0, 0).InsertBefore(
            $TxtResultado.Text + "`r`n"
        )
        $TxtStatus.Text = 'Status: E-mail aberto com assinatura do Outlook.'
    }
    catch {
        [System.Windows.MessageBox]::Show(
            "Erro ao abrir o e-mail no Outlook:`n`n$($_.Exception.Message)",
            "Erro"
        )
    }
})
# ------------------------------------------------------------
#Firewall
# ------------------------------------------------------------
$BtnCopiarE.Add_Click({
    if ([string]::IsNullOrWhiteSpace($TxtResultadoE.Text) -or
        $TxtResultadoE.Text -eq 'Aguardando dados...') {
        [System.Windows.MessageBox]::Show(
            'Gere a solicitacao antes de copiar.',
            'Atencao',
            [System.Windows.MessageBoxButton]::OK,
            [System.Windows.MessageBoxImage]::Information
        ) | Out-Null
        return
    }
    try {
        [Windows.Clipboard]::SetText($TxtResultadoE.Text)
        $TxtStatus.Text = 'Status: Dados do perfil Tripla copiados para o Firewall.'
    }
    catch {
        [System.Windows.MessageBox]::Show(
            'Nao foi possivel copiar os dados para o Firewall.',
            'Erro',
            [System.Windows.MessageBoxButton]::OK,
            [System.Windows.MessageBoxImage]::Error
        ) | Out-Null
    }
})
# ------------------------------------------------------------
# Atalho Ctrl + Enter para gerar.
# ------------------------------------------------------------
$Window.Add_KeyDown({
    param($sender, $e)
    if ($e.Key -eq [System.Windows.Input.Key]::Enter -and
        $e.KeyboardDevice.Modifiers -eq [System.Windows.Input.ModifierKeys]::Control) {
        $BtnGerar.RaiseEvent(
            (New-Object System.Windows.RoutedEventArgs(
                [System.Windows.Controls.Button]::ClickEvent
            ))
        )
    }
})
# ------------------------------------------------------------
#FINAL
$Window.ShowDialog() | Out-Null