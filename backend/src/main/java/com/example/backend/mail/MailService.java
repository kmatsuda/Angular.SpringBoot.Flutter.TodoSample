package com.example.backend.mail;

import com.example.backend.config.AppProperties;
import org.springframework.mail.SimpleMailMessage;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.stereotype.Service;

import java.time.Duration;

/** 各種メールの送信（開発時は Mailpit: SMTP localhost:1025 / 受信箱 http://localhost:8025） */
@Service
public class MailService {

    private static final String FOOTER = "\nお心当たりのない場合は、このメールを破棄してください。\n";

    private final JavaMailSender mailSender;
    private final AppProperties props;

    public MailService(JavaMailSender mailSender, AppProperties props) {
        this.mailSender = mailSender;
        this.props = props;
    }

    public void sendActivationCode(String to, String code, Duration expiry) {
        send(to, "【TODO 管理】確認コード: " + code, """
                TODO 管理へのご登録ありがとうございます。

                登録画面に下記の確認コード（6 桁）を入力し、パスワードを設定して登録を完了してください。

                確認コード: %s

                この確認コードの有効期限は %sです。
                """.formatted(code, format(expiry)) + FOOTER);
    }

    /** 登録済みのアドレスで再度登録された場合の通知（登録有無を画面に出さないため、メールで知らせる） */
    public void sendAlreadyRegistered(String to) {
        send(to, "【TODO 管理】ユーザー登録について", """
                このメールアドレスはすでに登録されています。
                下記の画面からサインインしてください。

                %s/signin

                パスワードを忘れた場合は、下記からパスワードを再設定できます。

                %s/forgot-password
                """.formatted(props.frontendBaseUrl(), props.frontendBaseUrl()) + FOOTER);
    }

    public void sendPasswordReset(String to, String url, Duration expiry) {
        send(to, "【TODO 管理】パスワード再設定のご案内", """
                パスワード再設定の依頼を受け付けました。

                下記の URL を開き、新しいパスワードを設定してください。

                %s

                この URL の有効期限は %sです。
                パスワードを再設定しない場合は、このメールを破棄してください（現在のパスワードのまま使えます）。
                """.formatted(url, format(expiry)));
    }

    public void sendPasswordChanged(String to) {
        send(to, "【TODO 管理】パスワードを変更しました", """
                TODO 管理のパスワードが変更されました。
                他のブラウザや端末でのサインインは解除されています。

                ご自身で変更していない場合は、すぐに下記からパスワードを再設定してください。

                %s/forgot-password
                """.formatted(props.frontendBaseUrl()));
    }

    /** 変更後のアドレス宛て: 確認 URL */
    public void sendEmailChangeConfirmation(String to, String url, Duration expiry) {
        send(to, "【TODO 管理】メールアドレス変更の確認", """
                TODO 管理のメールアドレスを、このアドレスに変更する手続きを受け付けました。

                下記の URL を開くと変更が完了します。

                %s

                この URL の有効期限は %sです。
                """.formatted(url, format(expiry)) + FOOTER);
    }

    /** 変更前のアドレス宛て: 手続きがあったことの通知 */
    public void sendEmailChangeRequested(String to, String newEmail) {
        send(to, "【TODO 管理】メールアドレス変更の手続きがありました", """
                TODO 管理のメールアドレスを %s に変更する手続きがありました。
                新しいアドレスで確認が済むと、変更が完了します。

                ご自身で手続きしていない場合は、パスワードが漏れている可能性があります。
                すぐに下記からパスワードを再設定してください。

                %s/forgot-password
                """.formatted(newEmail, props.frontendBaseUrl()));
    }

    public void sendWithdrawn(String to) {
        send(to, "【TODO 管理】退会手続きが完了しました", """
                TODO 管理の退会手続きが完了しました。
                登録されていた TODO はすべて削除しました。

                ご利用ありがとうございました。
                """);
    }

    private void send(String to, String subject, String text) {
        SimpleMailMessage message = new SimpleMailMessage();
        message.setFrom(props.mailFrom());
        message.setTo(to);
        message.setSubject(subject);
        message.setText(text);
        mailSender.send(message);
    }

    private static String format(Duration d) {
        return d.toHours() >= 1 && d.toMinutesPart() == 0 ? d.toHours() + " 時間" : d.toMinutes() + " 分";
    }
}
