import { Link } from "react-router-dom";
import { LegalPage } from "@/components/layout/LegalPage";
import { BUSINESS_IDENTITY } from "@/components/layout/business-identity";

/**
 * Privacy Policy — draft template.
 *
 * Tuned for a SaaS PaaS that:
 *   - authenticates via OIDC (Authentik) — collects email + name
 *   - stores customer-uploaded app code, env vars, pod configs, deployment logs
 *   - bills via a Merchant of Record (Dodo Payments) — FluxVale never sees card data
 *   - deploys customer code to self-hosted Kubernetes infrastructure
 *
 * Needs lawyer review before submission to Dodo Payments.
 */
export function PrivacyPage() {
  return (
    <LegalPage title="Privacy Policy" lastUpdated="2026-07-21">
      <p>
        This Privacy Policy describes how {BUSINESS_IDENTITY.legalName} (&ldquo;we,&rdquo;
        &ldquo;us,&rdquo; or &ldquo;our&rdquo;) collects, uses, and protects your information when
        you use our platform at {BUSINESS_IDENTITY.websiteUrl} (the &ldquo;Service&rdquo;). By using
        the Service, you agree to the practices described here.
      </p>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">1. Information we collect</h2>
        <h3 className="font-semibold text-content mt-4 mb-2">Information you provide</h3>
        <ul className="list-disc pl-6 space-y-1">
          <li>
            <strong>Account information:</strong> your name and email address, collected when you
            sign up via our identity provider (Authentik).
          </li>
          <li>
            <strong>Application data:</strong> source code, configuration files, environment
            variables, and deployment settings you upload or configure to deploy applications on the
            Service.
          </li>
          <li>
            <strong>Billing information:</strong> when you purchase credits, the transaction is
            handled by our Merchant of Record, Dodo Payments. We do not collect or store your card
            number, CVV, or full payment credentials.
          </li>
          <li>
            <strong>Communications:</strong> emails or support requests you send to us.
          </li>
        </ul>
        <h3 className="font-semibold text-content mt-4 mb-2">
          Information collected automatically
        </h3>
        <ul className="list-disc pl-6 space-y-1">
          <li>
            <strong>Usage data:</strong> logs of how you interact with the Service (deployment
            events, resource usage, error logs) needed to operate the Service and meter usage.
          </li>
          <li>
            <strong>Technical data:</strong> IP address, browser type, and similar information
            transmitted by your browser or our APIs.
          </li>
        </ul>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">
          2. How we use your information
        </h2>
        <ul className="list-disc pl-6 space-y-1">
          <li>To provide, operate, and maintain the Service;</li>
          <li>To create and manage your account and authenticate your sessions;</li>
          <li>To meter your resource usage and calculate billing;</li>
          <li>To deploy and run the applications you submit to the Service;</li>
          <li>To detect, prevent, and address technical issues, fraud, or abuse;</li>
          <li>To respond to your support requests and communications; and</li>
          <li>To comply with legal obligations.</li>
        </ul>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">3. Legal basis (GDPR)</h2>
        <p>
          For users in the European Economic Area, United Kingdom, or Switzerland, we process your
          personal data under the following bases:
        </p>
        <ul className="list-disc pl-6 space-y-1">
          <li>
            <strong>Contract:</strong> to provide the Service you signed up for;
          </li>
          <li>
            <strong>Legitimate interests:</strong> to detect fraud, secure the Service, and improve
            reliability;
          </li>
          <li>
            <strong>Legal obligation:</strong> to comply with applicable laws; and
          </li>
          <li>
            <strong>Consent:</strong> for any non-essential processing, which you can withdraw.
          </li>
        </ul>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">4. Subprocessors</h2>
        <p>
          We use the following third-party services (subprocessors) to operate the Service. Each
          processes only the data described.
        </p>
        <ul className="list-disc pl-6 space-y-1">
          <li>
            <strong>Authentik</strong> (self-hosted) &mdash; handles sign-in and stores your email
            and hashed password.
          </li>
          <li>
            <strong>Postmark</strong> &mdash; delivers transactional email (welcome, receipts,
            security notices).
          </li>
          <li>
            <strong>Cloudflare</strong> &mdash; DNS, TLS termination, and edge routing.
          </li>
          <li>
            <strong>Dodo Payments</strong> &mdash; Merchant of Record for credit purchases; handles
            payment processing, taxes, and invoicing on our behalf.
          </li>
          <li>
            <strong>Self-hosted infrastructure</strong> &mdash; the Service runs on infrastructure
            operated by {BUSINESS_IDENTITY.legalName}; customer application data does not leave our
            infrastructure except as described above.
          </li>
        </ul>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">5. Cookies</h2>
        <p>
          We use only <strong>essential session cookies</strong> required to keep you signed in. We
          do not use advertising, analytics, or cross-site tracking cookies. Because we do not use
          non-essential cookies, no consent banner is required.
        </p>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">6. Data retention</h2>
        <p>
          We retain your account information for as long as your account is active. Application data
          (code, configurations, logs) is retained while your applications are deployed and for a
          short period after deletion to allow recovery from accidental deletion. Billing records
          are retained as required by applicable tax and accounting laws.
        </p>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">7. Your rights</h2>
        <p>
          Depending on your jurisdiction, you may have the right to access, correct, export, or
          delete your personal data; object to or restrict processing; and withdraw consent. To
          exercise any of these rights, contact us at{" "}
          <a
            href={`mailto:${BUSINESS_IDENTITY.contactEmail}`}
            className="text-primary hover:underline"
          >
            {BUSINESS_IDENTITY.contactEmail}
          </a>
          .
        </p>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">8. Security</h2>
        <p>
          We protect your data with TLS in transit, access controls, and isolation between customer
          workloads on our Kubernetes infrastructure. No method of transmission or storage is fully
          secure, but we work to protect your information using industry-standard practices.
        </p>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">9. International transfers</h2>
        <p>
          Your data may be processed in countries other than your own (including the{" "}
          {BUSINESS_IDENTITY.country} and the United States) as needed to operate the Service. Where
          required, we rely on standard contractual clauses or equivalent safeguards for such
          transfers.
        </p>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">10. Changes to this policy</h2>
        <p>
          We may update this Privacy Policy from time to time. Material changes will be announced by
          email or a notice on the Service. Continued use after a change constitutes acceptance of
          the revised policy.
        </p>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">11. Contact us</h2>
        <p>
          Operated by {BUSINESS_IDENTITY.operatorName}, {BUSINESS_IDENTITY.country}. Questions?{" "}
          <a
            href={`mailto:${BUSINESS_IDENTITY.contactEmail}`}
            className="text-primary hover:underline"
          >
            {BUSINESS_IDENTITY.contactEmail}
          </a>
          . See also our{" "}
          <Link to="/terms" className="text-primary hover:underline">
            Terms of Service
          </Link>{" "}
          and{" "}
          <Link to="/refund" className="text-primary hover:underline">
            Refund Policy
          </Link>
          .
        </p>
      </section>
    </LegalPage>
  );
}
